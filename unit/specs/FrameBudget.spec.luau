--!strict

-- FrameBudget is the 50-player server challenge: percentiles and a
-- per-system budget report, and crawler sensing that gives the same answer
-- when it is split into batches. These specs are the challenge's checks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local FrameBudget = require(ReplicatedStorage.Shared.FrameBudget)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

-- Twenty CrawlerService frames: mostly 1 ms, two slow frames at 6 and 9.
local crawlerMs = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6, 9 }

-- True when the batches cover 1..count in min(count, actors) contiguous
-- ranges whose sizes differ by at most one.
local function batchesFair(batches: { { number } }, count: number, actors: number): boolean
	if count == 0 then
		return #batches == 0
	end
	if #batches ~= math.min(count, actors) then
		return false
	end
	local nextIndex, low, high = 1, math.huge, -math.huge
	for _, b in batches do
		local first, last = b[1], b[2]
		if first ~= nextIndex or last < first then
			return false
		end
		local size = last - first + 1
		low = math.min(low, size)
		high = math.max(high, size)
		nextIndex = last + 1
	end
	return nextIndex == count + 1 and high - low <= 1
end

describe("FrameBudget.percentile", function()
	it("takes the nearest rank", function()
		expect(FrameBudget.percentile(crawlerMs, 50)).toBe(1)
		expect(FrameBudget.percentile(crawlerMs, 95)).toBe(6)
		expect(FrameBudget.percentile(crawlerMs, 100)).toBe(9)
	end)

	it("is 0 for no samples", function()
		expect(FrameBudget.percentile({}, 95)).toBe(0)
	end)

	it("sorts a copy, not the caller's table", function()
		local unsorted = { 5, 1, 3 }
		FrameBudget.percentile(unsorted, 50)
		expect(unsorted).toEqual({ 5, 1, 3 })
	end)
end)

describe("FrameBudget.report", function()
	local lines = FrameBudget.report({
		CrawlerService = crawlerMs,
		DroneService = { 0.4, 0.5, 0.5, 0.6 },
		CombatService = { 0.1, 0.2 },
	}, {
		CrawlerService = 3,
		DroneService = 1,
	})
	local byName: { [string]: FrameBudget.SystemLine } = {}
	for _, line in lines do
		byName[line.name] = line
	end

	it("has one line per system, slowest p95 first", function()
		expect(lines).toHaveLength(3)
		expect(lines[1].name).toBe("CrawlerService")
	end)

	it("marks a system over when p95 is above its budget", function()
		expect(byName.CrawlerService.p95).toBe(6)
		expect(byName.CrawlerService.over).toBe(true)
		expect(byName.DroneService.over).toBe(false)
		expect(byName.DroneService.budget).toBe(1)
	end)

	it("counts a system with no budget line as over", function()
		expect(byName.CombatService.over).toBe(true)
	end)

	it("skips a system with no samples", function()
		expect(FrameBudget.report({ Empty = {} }, {})).toHaveLength(0)
	end)
end)

describe("FrameBudget.frameSample", function()
	it("is the server's scheduler time in milliseconds", function()
		local ms, interval = FrameBudget.frameSample(0.004, 1 / 60)
		expect(ms).toBeCloseTo(4, 6)
		expect(interval).toBe(false)
	end)

	it("falls back to the frame interval when the stat is unreadable", function()
		local ms, interval = FrameBudget.frameSample(nil, 1 / 60)
		expect(ms).toBeCloseTo(16.6667, 3)
		expect(interval).toBe(true)
		local _, nanInterval = FrameBudget.frameSample(0 / 0, 1 / 60)
		expect(nanInterval).toBe(true)
	end)
end)

describe("FrameBudget.report with an informational line", function()
	local lines = FrameBudget.report({
		Frame = { 3, 4, 5, 4 },
		FrameInterval = { 16.7, 16.7, 19, 16.7 },
		CrawlerService = { 1, 2 },
	}, {
		Frame = 16.7,
		CrawlerService = 3,
	}, { FrameInterval = true })
	local byName: { [string]: FrameBudget.SystemLine } = {}
	for _, line in lines do
		byName[line.name] = line
	end

	it("never marks the info line over, even at 19 ms", function()
		expect(byName.FrameInterval.p95).toBe(19)
		expect(byName.FrameInterval.over).toBe(false)
		expect(byName.FrameInterval.info).toBe(true)
		expect(byName.FrameInterval.budget).toBe(0)
	end)

	it("puts the info line last and judges Frame by server work", function()
		expect(lines[#lines].name).toBe("FrameInterval")
		expect(byName.Frame.over).toBe(false)
		expect(byName.Frame.info).toBeNil()
	end)
end)

describe("FrameBudget.sense", function()
	local players: { FrameBudget.Player } = {
		{ id = 1, position = Vector3.new(10, 3, 0), alive = true },
		{ id = 2, position = Vector3.new(-10, 3, 0), alive = true }, -- same distance as 1
		{ id = 3, position = Vector3.new(2, 3, 0), alive = false }, -- nearest, but dead
		{ id = 4, position = Vector3.new(0, 50, 5), alive = true }, -- 5 on the ground plan
	}

	it("ignores height", function()
		local target, distance = FrameBudget.sense(Vector3.new(0, 2.5, 0), players)
		expect(target).toBe(4)
		expect(distance).toBe(5)
	end)

	it("gives a tie to the lower id whatever the order", function()
		local forward = FrameBudget.sense(Vector3.zero, { players[1], players[2], players[3] })
		local backward = FrameBudget.sense(Vector3.zero, { players[3], players[2], players[1] })
		expect(forward).toBe(1)
		expect(backward).toBe(1)
	end)

	it("never picks a dead player", function()
		local target = FrameBudget.sense(Vector3.new(2, 3, 0), { players[4], players[3], players[2], players[1] })
		expect(target).never.toBe(3)
	end)

	it("returns nil when nobody is alive", function()
		local target = FrameBudget.sense(Vector3.zero, { { id = 9, position = Vector3.zero, alive = false } })
		expect(target).toBeNil()
	end)
end)

describe("FrameBudget.splitBatches", function()
	it("splits evenly, with the remainder in the first batches", function()
		expect(batchesFair(FrameBudget.splitBatches(40, 8), 40, 8)).toBe(true)
		expect(batchesFair(FrameBudget.splitBatches(10, 4), 10, 4)).toBe(true)
		expect(FrameBudget.splitBatches(10, 4)).toEqual({ { 1, 3 }, { 4, 6 }, { 7, 8 }, { 9, 10 } })
	end)

	it("uses fewer batches than actors for few crawlers", function()
		expect(batchesFair(FrameBudget.splitBatches(3, 8), 3, 8)).toBe(true)
	end)

	it("makes no batch for no crawlers", function()
		expect(FrameBudget.splitBatches(0, 8)).toHaveLength(0)
	end)
end)

describe("FrameBudget.senseAll", function()
	it("gives the serial answer from 8 batches that read players backwards", function()
		local crawlers: { FrameBudget.Crawler } = {}
		for i = 1, 40 do
			local angle = i * 0.7
			table.insert(
				crawlers,
				{ id = 100 + i, position = Vector3.new(math.cos(angle) * 30, 2.5, math.sin(angle) * 30) }
			)
		end
		local many: { FrameBudget.Player } = {}
		for i = 1, 50 do
			local angle = i * 1.3
			table.insert(many, {
				id = i,
				position = Vector3.new(math.round(math.cos(angle) * 40), 3, math.round(math.sin(angle) * 40)),
				alive = i % 7 ~= 0,
			})
		end
		-- Two players on the same spot, so ties really happen.
		table.insert(many, { id = 51, position = many[1].position, alive = true })
		local serial = FrameBudget.senseAll(crawlers, many, 1, false)
		local batched = FrameBudget.senseAll(crawlers, many, 8, true)
		for _, crawler in crawlers do
			expect(batched[crawler.id]).toEqual(serial[crawler.id])
		end
	end)
end)
