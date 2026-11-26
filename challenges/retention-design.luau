--!strict

-- Starts from m14-ship.
-- Level 3 check for the retention-design lesson. Reads only
-- work/retention_rules.luau: UTC day/week keys, deterministic daily quest
-- rotation without duplicates, quest progress and idempotent claims, and a
-- forgiving streak with a 1-day grace window on a 7-day cooldown.

type QuestDef = {
	id: string,
	kind: "daily" | "weekly",
	event: string,
	target: number,
	reward: number,
}

type QuestSlot = {
	id: string,
	progress: number,
	target: number,
	reward: number,
	claimed: boolean,
}

type StreakState = {
	count: number,
	lastDay: number?,
	lastGraceDay: number?,
}

local Retention = require(script.Parent:WaitForChild("work"):WaitForChild("retention_rules")) :: {
	SECONDS_PER_DAY: number,
	SECONDS_PER_WEEK: number,
	DAILY_COUNT: number,
	GRACE_COOLDOWN_DAYS: number,
	utcDay: (unixSeconds: number) -> number,
	utcWeek: (unixSeconds: number) -> number,
	pickDailies: (pool: { QuestDef }, dayKey: number, count: number) -> { QuestDef },
	recordProgress: (slots: { QuestSlot }, defsById: { [string]: QuestDef }, event: string, amount: number) -> (),
	claimQuest: (slot: QuestSlot) -> (boolean, number),
	advanceStreak: (state: StreakState, today: number) -> (StreakState, string),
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

local function allDistinct(list: { QuestDef }): boolean
	local seen: { [string]: boolean } = {}
	for _, item in list do
		if seen[item.id] then
			return false
		end
		seen[item.id] = true
	end
	return true
end

local function sameIds(a: { QuestDef }, b: { QuestDef }): boolean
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

local function run(ctx: ChallengeCtx?)
	expect(
		ctx,
		"utc_day_rollover",
		Retention.utcDay(86399) == 0 and Retention.utcDay(86400) == 1 and Retention.utcDay(172800 + 3600) == 2,
		"utcDay divides by 86400 and floors, rolling over cleanly at UTC midnight"
	)
	expect(
		ctx,
		"utc_week_rollover",
		Retention.utcWeek(604799) == 0 and Retention.utcWeek(604800) == 1,
		"utcWeek divides by 604800 and floors"
	)

	local pool: { QuestDef } = {
		{ id = "d_coins", kind = "daily", event = "coins_collected", target = 20, reward = 15 },
		{ id = "d_hits", kind = "daily", event = "drone_hit", target = 6, reward = 15 },
		{ id = "d_survive", kind = "daily", event = "drill_survived", target = 2, reward = 20 },
		{ id = "d_crawler", kind = "daily", event = "crawler_down", target = 2, reward = 15 },
		{ id = "d_shop", kind = "daily", event = "item_bought", target = 1, reward = 10 },
	}
	local dayA1 = Retention.pickDailies(pool, 20400, 3)
	local dayA2 = Retention.pickDailies(pool, 20400, 3)
	expect(
		ctx,
		"dailies_deterministic_distinct",
		#dayA1 == 3 and allDistinct(dayA1) and sameIds(dayA1, dayA2),
		"pickDailies returns 3 distinct quests and the exact same list for the same dayKey"
	)

	local rotated = false
	for offset = 1, 7 do
		local other = Retention.pickDailies(pool, 20400 + offset, 3)
		if #other == 3 and allDistinct(other) and not sameIds(dayA1, other) then
			rotated = true
			break
		end
	end
	expect(ctx, "dailies_rotate_across_days", rotated, "different UTC days rotate the daily selection")

	local capped = Retention.pickDailies(pool, 20400, 12)
	expect(
		ctx,
		"dailies_clamped_to_pool",
		#capped == #pool and allDistinct(capped),
		"requesting more quests than the pool size returns each pool entry once"
	)

	local defsById: { [string]: QuestDef } = {}
	for _, def in pool do
		defsById[def.id] = def
	end
	local slots: { QuestSlot } = {
		{ id = "d_coins", progress = 0, target = 20, reward = 15, claimed = false },
		{ id = "d_hits", progress = 0, target = 6, reward = 15, claimed = false },
	}
	Retention.recordProgress(slots, defsById, "coins_collected", 15)
	Retention.recordProgress(slots, defsById, "coins_collected", 10)
	Retention.recordProgress(slots, defsById, "coins_collected", -5)
	expect(
		ctx,
		"progress_clamps_and_filters",
		slots[1].progress == 20 and slots[2].progress == 0,
		"recordProgress updates only matching events, ignores non-positive amounts and clamps at target"
	)

	local earlyOk, earlyReward = Retention.claimQuest(slots[2])
	expect(
		ctx,
		"claim_rejects_incomplete",
		not earlyOk and earlyReward == 0 and not slots[2].claimed,
		"an incomplete quest cannot be claimed"
	)

	local firstOk, firstReward = Retention.claimQuest(slots[1])
	local secondOk, secondReward = Retention.claimQuest(slots[1])
	expect(
		ctx,
		"claim_once_only",
		firstOk and firstReward == 15 and slots[1].claimed and not secondOk and secondReward == 0,
		"a completed quest pays its reward once and refuses a repeat claim"
	)

	local s0: StreakState = { count = 0, lastDay = nil, lastGraceDay = nil }
	local s1, st1 = Retention.advanceStreak(s0, 100)
	expect(
		ctx,
		"streak_start",
		st1 == "started" and s1.count == 1 and s1.lastDay == 100 and s0.count == 0,
		"first visit starts streak at 1 without mutating input"
	)

	local sSame, stSame = Retention.advanceStreak(s1, 100)
	expect(
		ctx,
		"streak_same_day_noop",
		stSame == "same_day" and sSame.count == 1 and sSame.lastDay == 100,
		"a second day played in the same UTC day keeps the streak unchanged"
	)

	local s2, st2 = Retention.advanceStreak(s1, 101)
	expect(
		ctx,
		"streak_next_day",
		st2 == "incremented" and s2.count == 2 and s2.lastDay == 101,
		"playing the next UTC day increments the streak"
	)

	local sGrace, stGrace = Retention.advanceStreak(s2, 103)
	expect(
		ctx,
		"streak_grace_day",
		stGrace == "grace_used" and sGrace.count == 3 and sGrace.lastDay == 103 and sGrace.lastGraceDay == 103,
		"missing exactly one day uses the grace window and preserves the streak"
	)

	local sCooldownFail, stCooldownFail = Retention.advanceStreak(sGrace, 105)
	expect(
		ctx,
		"streak_grace_cooldown",
		stCooldownFail == "reset" and sCooldownFail.count == 1 and sCooldownFail.lastDay == 105,
		"a second missed day inside GRACE_COOLDOWN_DAYS resets the streak to 1"
	)

	local readyForGrace: StreakState = { count = 9, lastDay = 110, lastGraceDay = 103 }
	local sGraceAgain, stGraceAgain = Retention.advanceStreak(readyForGrace, 112)
	expect(
		ctx,
		"streak_grace_recharges",
		stGraceAgain == "grace_used" and sGraceAgain.count == 10 and sGraceAgain.lastGraceDay == 112,
		"grace is available again once GRACE_COOLDOWN_DAYS have passed"
	)

	local sLongGap, stLongGap = Retention.advanceStreak(s2, 105)
	expect(
		ctx,
		"streak_multi_day_gap_resets",
		stLongGap == "reset" and sLongGap.count == 1 and sLongGap.lastDay == 105,
		"missing two or more full days resets the streak even when grace is unused"
	)

	print("TEST SUITE DONE")
end

return {
	name = "retention-design",
	milestone = "m14-ship",
	run = run,
}
