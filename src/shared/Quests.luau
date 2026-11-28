--!strict

-- Rules for the quest board and the daily streak.
-- It turns Unix time into UTC day and week numbers.
-- It picks the same daily quests for every player on a given day.
-- It tracks quest progress and pays each reward only once.
-- It keeps a streak going through one missed day, with a 7-day cooldown.
-- Nothing here calls Roblox, so callers pass in os.time() and profile data.
-- This is the finished version of the retention-design challenge (retention_rules),
-- under the lesson's name. The quest pool itself is data/quests.json.

local Quests = {}

Quests.SECONDS_PER_DAY = 86400
Quests.SECONDS_PER_WEEK = 604800
Quests.DAILY_COUNT = 3
Quests.GRACE_COOLDOWN_DAYS = 7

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
function Quests.utcDay(unixSeconds: number): number
	return math.floor(unixSeconds / Quests.SECONDS_PER_DAY)
end

-- Whole UTC week number from a Unix timestamp (seconds).
function Quests.utcWeek(unixSeconds: number): number
	return math.floor(unixSeconds / Quests.SECONDS_PER_WEEK)
end

-- Picks `count` distinct quests from `pool`, the same ones for the same dayKey.
function Quests.pickDailies(pool: { QuestDef }, dayKey: number, count: number): { QuestDef }
	local available = table.clone(pool)
	local picked: { QuestDef } = {}
	local limit = math.min(math.max(count, 0), #available)
	local state = math.abs(dayKey * 48271 + 17) % 65537
	for _ = 1, limit do
		state = (state * 48271 + 17) % 65537
		local index = (state % #available) + 1
		table.insert(picked, available[index])
		table.remove(available, index)
	end
	return picked
end

-- Adds `amount` to every unclaimed slot whose quest listens for `event`.
function Quests.recordProgress(slots: { QuestSlot }, defsById: { [string]: QuestDef }, event: string, amount: number)
	if amount <= 0 then
		return
	end
	for _, slot in slots do
		local def = defsById[slot.id]
		if def ~= nil and def.event == event and not slot.claimed then
			slot.progress = math.min(slot.target, slot.progress + amount)
		end
	end
end

-- Claims a finished slot once. Returns (true, reward) or (false, 0).
function Quests.claimQuest(slot: QuestSlot): (boolean, number)
	if slot.claimed or slot.progress < slot.target then
		return false, 0
	end
	slot.claimed = true
	return true, slot.reward
end

-- Updates the streak for UTC day `today`. Returns a new state and a status:
-- "started", "same_day", "incremented", "grace_used" or "reset".
function Quests.advanceStreak(state: StreakState, today: number): (StreakState, string)
	local last = state.lastDay
	if last == nil then
		return { count = 1, lastDay = today, lastGraceDay = state.lastGraceDay }, "started"
	end
	local gap = today - last
	if gap <= 0 then
		return { count = state.count, lastDay = last, lastGraceDay = state.lastGraceDay }, "same_day"
	end
	if gap == 1 then
		return { count = state.count + 1, lastDay = today, lastGraceDay = state.lastGraceDay }, "incremented"
	end
	if gap == 2 then
		local lastGrace = state.lastGraceDay
		local graceReady = lastGrace == nil or (today - lastGrace) >= Quests.GRACE_COOLDOWN_DAYS
		if graceReady then
			return { count = state.count + 1, lastDay = today, lastGraceDay = today }, "grace_used"
		end
	end
	return { count = 1, lastDay = today, lastGraceDay = state.lastGraceDay }, "reset"
end

return Quests
