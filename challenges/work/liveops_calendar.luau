--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. LiveOps calendar and config-driven Scrap Rush event rules.
--
-- A 12-week calendar drives events through Experience Configs and FlagService
-- without shipping a new place version for every beat. Implement the five
-- pure rules below:
--   1. isBeatActive: enabled == true, valid window (endsAt > startsAt when both
--      exist), and startsAt <= now < endsAt.
--   2. resolveMultiplier: 1 unless enabled == true; finite numeric values clamp
--      to [1, maxMult]; missing, NaN, infinite, or non-number values fall back
--      to math.clamp(defaultMult, 1, maxMult).
--   3. hasOverlap: true when any two enabled beats with finite startsAt and
--      endsAt overlap (a.startsAt < b.endsAt and b.startsAt < a.endsAt).
--      Back-to-back beats (a.endsAt == b.startsAt) do not overlap.
--   4. qaGateReady: returns true, "ready" only when stagedTested is true,
--      killSwitchKey is a non-empty string, rollbackPlan is true, and
--      kpiTarget is a non-empty string; otherwise false and the first missing
--      reason ("staging", "kill_switch", "rollback", or "kpi").
--   5. kpiLiftPercent: ((eventValue - baseline) / baseline) * 100, or nil
--      when baseline <= 0.
-- Do not edit challenges/liveops-calendar.luau.

export type EventBeat = {
	id: string,
	enabled: boolean,
	startsAt: number?,
	endsAt: number?,
	multiplier: number?,
}

export type QaGate = {
	stagedTested: boolean,
	killSwitchKey: string?,
	rollbackPlan: boolean,
	kpiTarget: string?,
}

local LiveOpsCalendar = {}

function LiveOpsCalendar.isBeatActive(beat: EventBeat, now: number): boolean
	return beat.enabled == true
end

function LiveOpsCalendar.resolveMultiplier(
	enabled: unknown,
	rawValue: unknown,
	defaultMult: number,
	maxMult: number
): number
	if enabled == true and typeof(rawValue) == "number" then
		return rawValue
	end
	return defaultMult
end

function LiveOpsCalendar.hasOverlap(beats: { EventBeat }): boolean
	return false
end

function LiveOpsCalendar.qaGateReady(gate: QaGate): (boolean, string)
	return true, "ready"
end

function LiveOpsCalendar.kpiLiftPercent(baseline: number, eventValue: number): number?
	return (eventValue - baseline) / baseline * 100
end

return LiveOpsCalendar
