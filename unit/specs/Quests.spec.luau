--!strict

-- UTC keys, daily quest rotation, quest claims and the forgiving streak.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Quests = require(ReplicatedStorage.Shared.Quests)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local pool: { Quests.QuestDef } = {
	{ id = "d_coins", kind = "daily", event = "coins_collected", target = 20, reward = 15 },
	{ id = "d_hits", kind = "daily", event = "drone_hit", target = 6, reward = 15 },
	{ id = "d_survive", kind = "daily", event = "drill_survived", target = 2, reward = 20 },
	{ id = "d_crawler", kind = "daily", event = "crawler_down", target = 2, reward = 15 },
	{ id = "d_shop", kind = "daily", event = "item_bought", target = 1, reward = 10 },
}

local function allDistinct(list: { Quests.QuestDef }): boolean
	local seen: { [string]: boolean } = {}
	for _, item in list do
		if seen[item.id] then
			return false
		end
		seen[item.id] = true
	end
	return true
end

local function sameIds(a: { Quests.QuestDef }, b: { Quests.QuestDef }): boolean
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i].id ~= b[i].id then
			return false
		end
	end
	return true
end

describe("Quests constants", function()
	it("exposes the tuning values", function()
		expect(Quests.SECONDS_PER_DAY).toBe(86400)
		expect(Quests.SECONDS_PER_WEEK).toBe(604800)
		expect(Quests.DAILY_COUNT).toBe(3)
		expect(Quests.GRACE_COOLDOWN_DAYS).toBe(7)
	end)
end)

describe("Quests.utcDay and utcWeek", function()
	it("rolls the day over at UTC midnight", function()
		expect(Quests.utcDay(86399)).toBe(0)
		expect(Quests.utcDay(86400)).toBe(1)
		expect(Quests.utcDay(172800 + 3600)).toBe(2)
	end)

	it("rolls the week over every 604800 seconds", function()
		expect(Quests.utcWeek(604799)).toBe(0)
		expect(Quests.utcWeek(604800)).toBe(1)
	end)
end)

describe("Quests.pickDailies", function()
	it("is deterministic and distinct for the same day", function()
		local dayA1 = Quests.pickDailies(pool, 20400, 3)
		local dayA2 = Quests.pickDailies(pool, 20400, 3)
		expect(dayA1).toHaveLength(3)
		expect(allDistinct(dayA1)).toBe(true)
		expect(sameIds(dayA1, dayA2)).toBe(true)
	end)

	it("rotates across days", function()
		local dayA1 = Quests.pickDailies(pool, 20400, 3)
		local rotated = false
		for offset = 1, 7 do
			local other = Quests.pickDailies(pool, 20400 + offset, 3)
			if #other == 3 and allDistinct(other) and not sameIds(dayA1, other) then
				rotated = true
				break
			end
		end
		expect(rotated).toBe(true)
	end)

	it("clamps to the pool size", function()
		local capped = Quests.pickDailies(pool, 20400, 12)
		expect(capped).toHaveLength(#pool)
		expect(allDistinct(capped)).toBe(true)
	end)

	it("returns nothing for a non-positive count", function()
		expect(Quests.pickDailies(pool, 20400, 0)).toHaveLength(0)
		expect(Quests.pickDailies(pool, 20400, -2)).toHaveLength(0)
	end)
end)

describe("Quests quests", function()
	local function setup()
		local defsById: { [string]: Quests.QuestDef } = {}
		for _, def in pool do
			defsById[def.id] = def
		end
		local slots: { Quests.QuestSlot } = {
			{ id = "d_coins", progress = 0, target = 20, reward = 15, claimed = false },
			{ id = "d_hits", progress = 0, target = 6, reward = 15, claimed = false },
		}
		return defsById, slots
	end

	it("updates only matching events, ignores non-positive amounts and clamps", function()
		local defsById, slots = setup()
		Quests.recordProgress(slots, defsById, "coins_collected", 15)
		Quests.recordProgress(slots, defsById, "coins_collected", 10)
		Quests.recordProgress(slots, defsById, "coins_collected", -5)
		expect(slots[1].progress).toBe(20)
		expect(slots[2].progress).toBe(0)
	end)

	it("rejects an incomplete claim", function()
		local _, slots = setup()
		local ok, reward = Quests.claimQuest(slots[2])
		expect(ok).toBe(false)
		expect(reward).toBe(0)
		expect(slots[2].claimed).toBe(false)
	end)

	it("pays a completed quest once", function()
		local defsById, slots = setup()
		Quests.recordProgress(slots, defsById, "coins_collected", 20)
		local firstOk, firstReward = Quests.claimQuest(slots[1])
		local secondOk, secondReward = Quests.claimQuest(slots[1])
		expect(firstOk).toBe(true)
		expect(firstReward).toBe(15)
		expect(slots[1].claimed).toBe(true)
		expect(secondOk).toBe(false)
		expect(secondReward).toBe(0)
	end)

	it("ignores claimed slots when recording progress", function()
		local defsById, slots = setup()
		slots[1].claimed = true
		Quests.recordProgress(slots, defsById, "coins_collected", 5)
		expect(slots[1].progress).toBe(0)
	end)
end)

describe("Quests.advanceStreak", function()
	local fresh: Quests.StreakState = { count = 0, lastDay = nil, lastGraceDay = nil }

	it("starts a streak without mutating the input", function()
		local s1, status = Quests.advanceStreak(fresh, 100)
		expect(status).toBe("started")
		expect(s1.count).toBe(1)
		expect(s1.lastDay).toBe(100)
		expect(fresh.count).toBe(0)
	end)

	it("keeps the streak on the same day", function()
		local s1 = Quests.advanceStreak(fresh, 100)
		local same, status = Quests.advanceStreak(s1, 100)
		expect(status).toBe("same_day")
		expect(same.count).toBe(1)
		expect(same.lastDay).toBe(100)
	end)

	it("increments on the next day", function()
		local s1 = Quests.advanceStreak(fresh, 100)
		local s2, status = Quests.advanceStreak(s1, 101)
		expect(status).toBe("incremented")
		expect(s2.count).toBe(2)
		expect(s2.lastDay).toBe(101)
	end)

	it("uses the grace day after one missed day", function()
		local s1 = Quests.advanceStreak(fresh, 100)
		local s2 = Quests.advanceStreak(s1, 101)
		local grace, status = Quests.advanceStreak(s2, 103)
		expect(status).toBe("grace_used")
		expect(grace.count).toBe(3)
		expect(grace.lastDay).toBe(103)
		expect(grace.lastGraceDay).toBe(103)
	end)

	it("resets when grace is still on cooldown", function()
		local s1 = Quests.advanceStreak(fresh, 100)
		local s2 = Quests.advanceStreak(s1, 101)
		local grace = Quests.advanceStreak(s2, 103)
		local after, status = Quests.advanceStreak(grace, 105)
		expect(status).toBe("reset")
		expect(after.count).toBe(1)
		expect(after.lastDay).toBe(105)
	end)

	it("recharges grace after the cooldown", function()
		local ready: Quests.StreakState = { count = 9, lastDay = 110, lastGraceDay = 103 }
		local again, status = Quests.advanceStreak(ready, 112)
		expect(status).toBe("grace_used")
		expect(again.count).toBe(10)
		expect(again.lastGraceDay).toBe(112)
	end)

	it("resets after two or more missed days", function()
		local s1 = Quests.advanceStreak(fresh, 100)
		local s2 = Quests.advanceStreak(s1, 101)
		local long, status = Quests.advanceStreak(s2, 105)
		expect(status).toBe("reset")
		expect(long.count).toBe(1)
		expect(long.lastDay).toBe(105)
	end)
end)
