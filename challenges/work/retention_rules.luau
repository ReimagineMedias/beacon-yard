--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Pure retention rules for Beacon Yard's quest board and
-- forgiving daily streak. Do not edit retention-design.luau.
--
-- None of these call Roblox. Server services pass in os.time(), profile
-- tables and quest definitions so every rollover and grace-day edge case
-- can be checked without waiting 24 hours.

local Retention = {}

Retention.SECONDS_PER_DAY = 86400
Retention.SECONDS_PER_WEEK = 604800
Retention.DAILY_COUNT = 3
Retention.GRACE_COOLDOWN_DAYS = 7

export type QuestDef = {
	id: string,
	kind: "daily" | "weekly",
	event: string,
	target: number,
	reward: number,
}

export type QuestSlot = {
	id: string,
	progress: number,
	target: number,
	reward: number,
	claimed: boolean,
}

export type StreakState = {
	count: number,
	lastDay: number?,
	lastGraceDay: number?,
}

-- Whole UTC day number from a Unix timestamp (seconds).
function Retention.utcDay(unixSeconds: number): number
	return 0
end

-- Whole UTC week number from a Unix timestamp (seconds).
function Retention.utcWeek(unixSeconds: number): number
	return 0
end

-- Picks `count` distinct daily quests from `pool` for `dayKey`.
-- Must be deterministic for the same dayKey, return no duplicate ids, and
-- never pick more items than exist in `pool`.
function Retention.pickDailies(pool: { QuestDef }, dayKey: number, count: number): { QuestDef }
	return {}
end

-- Advances every matching quest slot for `event` by `amount` (ignoring
-- non-positive amounts and already-claimed slots), clamping progress at target.
function Retention.recordProgress(slots: { QuestSlot }, defsById: { [string]: QuestDef }, event: string, amount: number)
	return
end

-- Claims a completed, unclaimed slot. Returns (true, reward) once and marks
-- slot.claimed = true; returns (false, 0) when incomplete or already claimed.
function Retention.claimQuest(slot: QuestSlot): (boolean, number)
	return false, 0
end

-- Updates a player's streak on UTC day `today`:
--   first visit (lastDay == nil): count = 1, status = "started"
--   same day or older (today <= lastDay): no change, status = "same_day"
--   next day (gap == 1): count += 1, status = "incremented"
--   one missed day (gap == 2):
--     if grace is available (lastGraceDay == nil or today - lastGraceDay >= GRACE_COOLDOWN_DAYS):
--       count += 1, lastGraceDay = today, status = "grace_used"
--     else:
--       count = 1, status = "reset"
--   two or more missed days (gap >= 3): count = 1, status = "reset"
-- Returns (newState, status) without mutating the input table.
function Retention.advanceStreak(state: StreakState, today: number): (StreakState, string)
	return {
		count = state.count,
		lastDay = state.lastDay,
		lastGraceDay = state.lastGraceDay,
	}, "same_day"
end

return Retention
