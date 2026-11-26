--!strict

-- Starts from m14-ship.
-- Level 3 check for the 50-player server lesson. Not part of the default
-- suite. It reads the learner file work/frame_budget.luau: percentiles and
-- a per-system budget report, and crawler sensing split into batches that
-- must give the same answer as sensing serially. No Actor is created, so
-- it runs from the command bar in Edit or Play.

type SystemLine = { name: string, p50: number, p95: number, budget: number, over: boolean }
type Player = { id: number, position: Vector3, alive: boolean }
type Crawler = { id: number, position: Vector3 }
type Sensed = { target: number?, distance: number? }

type FrameBudget = {
	percentile: (samples: { number }, p: number) -> number,
	report: (samples: { [string]: { number } }, budgets: { [string]: number }) -> { SystemLine },
	sense: (position: Vector3, players: { Player }) -> (number?, number?),
	splitBatches: (count: number, actors: number) -> { { number } },
	senseAll: (
		crawlers: { Crawler },
		players: { Player },
		actors: number,
		reverseEachBatch: boolean
	) -> { [number]: Sensed },
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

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

local function check(F: FrameBudget, ctx: ChallengeCtx?)
	-- Twenty CrawlerService frames: mostly 1 ms, two slow frames at 6 and 9.
	local crawlerMs = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6, 9 }
	expect(ctx, "p50", F.percentile(crawlerMs, 50) == 1, "the median of mostly 1 ms frames is 1")
	expect(ctx, "p95", F.percentile(crawlerMs, 95) == 6, "rank ceil(0.95 * 20) = 19 of the sorted list is 6 ms")
	expect(ctx, "p100", F.percentile(crawlerMs, 100) == 9, "the 100th percentile is the slowest frame")
	expect(ctx, "p_empty", F.percentile({}, 95) == 0, "no samples give 0")
	local unsorted = { 5, 1, 3 }
	F.percentile(unsorted, 50)
	expect(
		ctx,
		"p_no_sort",
		unsorted[1] == 5 and unsorted[2] == 1 and unsorted[3] == 3,
		"percentile must sort a copy, not the caller's table"
	)

	local lines = F.report({
		CrawlerService = crawlerMs,
		DroneService = { 0.4, 0.5, 0.5, 0.6 },
		CombatService = { 0.1, 0.2 },
	}, {
		CrawlerService = 3,
		DroneService = 1,
	})
	local byName: { [string]: SystemLine } = {}
	for _, line in lines do
		byName[line.name] = line
	end
	expect(ctx, "report_rows", #lines == 3, "one line per system with samples")
	expect(ctx, "report_order", lines[1] ~= nil and lines[1].name == "CrawlerService", "the slowest p95 comes first")
	expect(
		ctx,
		"report_over",
		byName.CrawlerService ~= nil and byName.CrawlerService.over == true and byName.CrawlerService.p95 == 6,
		"CrawlerService has p95 6 ms against a 3 ms budget, so it is over"
	)
	expect(
		ctx,
		"report_ok",
		byName.DroneService ~= nil and byName.DroneService.over == false and byName.DroneService.budget == 1,
		"DroneService has p95 0.6 ms against 1 ms, so it is within budget"
	)
	expect(
		ctx,
		"report_no_budget",
		byName.CombatService ~= nil and byName.CombatService.over == true,
		"CombatService has no budget line, so it counts as over"
	)

	local players: { Player } = {
		{ id = 1, position = Vector3.new(10, 3, 0), alive = true },
		{ id = 2, position = Vector3.new(-10, 3, 0), alive = true }, -- same distance as 1
		{ id = 3, position = Vector3.new(2, 3, 0), alive = false }, -- nearest, but dead
		{ id = 4, position = Vector3.new(0, 50, 5), alive = true }, -- 5 on the ground plan
	}
	local target, distance = F.sense(Vector3.new(0, 2.5, 0), players)
	expect(
		ctx,
		"sense_flat",
		target == 4 and distance == 5,
		"player 4 is 5 studs away on the ground plan; height does not count"
	)
	local reversed = { players[4], players[3], players[2], players[1] }
	local noFour = { players[1], players[2], players[3] }
	local noFourReversed = { players[3], players[2], players[1] }
	local tA = F.sense(Vector3.zero, noFour)
	local tB = F.sense(Vector3.zero, noFourReversed)
	expect(ctx, "sense_tie", tA == 1 and tB == 1, "players 1 and 2 tie at 10 studs; the lower id wins in either order")
	expect(ctx, "sense_dead", (F.sense(Vector3.new(2, 3, 0), reversed)) ~= 3, "a dead player is never a target")
	local none = F.sense(Vector3.zero, { { id = 9, position = Vector3.zero, alive = false } })
	expect(ctx, "sense_none", none == nil, "nobody alive means no target")

	expect(ctx, "split_even", batchesFair(F.splitBatches(40, 8), 40, 8), "40 crawlers on 8 actors: eight batches of 5")
	expect(
		ctx,
		"split_remainder",
		batchesFair(F.splitBatches(10, 4), 10, 4),
		"10 crawlers on 4 actors: sizes 3, 3, 2, 2 in order"
	)
	expect(ctx, "split_few", batchesFair(F.splitBatches(3, 8), 3, 8), "3 crawlers on 8 actors: three batches of 1")
	expect(ctx, "split_none", batchesFair(F.splitBatches(0, 8), 0, 8), "no crawlers, no batches")

	local crawlers: { Crawler } = {}
	for i = 1, 40 do
		local angle = i * 0.7
		table.insert(
			crawlers,
			{ id = 100 + i, position = Vector3.new(math.cos(angle) * 30, 2.5, math.sin(angle) * 30) }
		)
	end
	local many: { Player } = {}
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
	local serial = F.senseAll(crawlers, many, 1, false)
	local batched = F.senseAll(crawlers, many, 8, true)
	local same = true
	local counted = 0
	for _, crawler in crawlers do
		local a, b = serial[crawler.id], batched[crawler.id]
		if a == nil or b == nil or a.target ~= b.target or a.distance ~= b.distance then
			same = false
		end
		counted += 1
	end
	expect(
		ctx,
		"parallel_matches",
		same and counted == 40,
		"8 batches that read players backwards must give exactly the serial answer for all 40 crawlers"
	)
end

local function run(ctx: ChallengeCtx?)
	local work = script.Parent:WaitForChild("work"):WaitForChild("frame_budget")
	local F = require(work) :: FrameBudget
	check(F, ctx)
	print("TEST SUITE DONE")
end

return {
	name = "server-at-scale",
	milestone = "m14-ship",
	run = run,
	check = check,
}
