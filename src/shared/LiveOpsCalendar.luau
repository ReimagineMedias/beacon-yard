--!strict

-- The season calendar's rules the game uses for its event beats.
-- A beat is on only inside its window and only while it is enabled.
-- Multipliers are clamped so an event never lowers payouts or passes the cap.
-- Overlap checks keep two enabled beats from running at once.
-- The QA gate names the first thing missing before a beat may ship.
-- This is the finished version of the liveops-calendar challenge.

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
	if beat.enabled ~= true then
		return false
	end
	if beat.startsAt ~= nil and beat.endsAt ~= nil and beat.endsAt <= beat.startsAt then
		return false
	end
	if beat.startsAt ~= nil and now < beat.startsAt then
		return false
	end
	if beat.endsAt ~= nil and now >= beat.endsAt then
		return false
	end
	return true
end

function LiveOpsCalendar.resolveMultiplier(
	enabled: unknown,
	rawValue: unknown,
	defaultMult: number,
	maxMult: number
): number
	if enabled ~= true then
		return 1
	end
	if typeof(rawValue) == "number" and rawValue == rawValue and rawValue ~= math.huge and rawValue ~= -math.huge then
		return math.clamp(rawValue, 1, maxMult)
	end
	return math.clamp(defaultMult, 1, maxMult)
end

function LiveOpsCalendar.hasOverlap(beats: { EventBeat }): boolean
	for i = 1, #beats do
		local a = beats[i]
		if a.enabled == true and a.startsAt ~= nil and a.endsAt ~= nil and a.endsAt > a.startsAt then
			for j = i + 1, #beats do
				local b = beats[j]
				if b.enabled == true and b.startsAt ~= nil and b.endsAt ~= nil and b.endsAt > b.startsAt then
					if a.startsAt < b.endsAt and b.startsAt < a.endsAt then
						return true
					end
				end
			end
		end
	end
	return false
end

function LiveOpsCalendar.qaGateReady(gate: QaGate): (boolean, string)
	if gate.stagedTested ~= true then
		return false, "staging"
	end
	if typeof(gate.killSwitchKey) ~= "string" or #gate.killSwitchKey == 0 then
		return false, "kill_switch"
	end
	if gate.rollbackPlan ~= true then
		return false, "rollback"
	end
	if typeof(gate.kpiTarget) ~= "string" or #gate.kpiTarget == 0 then
		return false, "kpi"
	end
	return true, "ready"
end

function LiveOpsCalendar.kpiLiftPercent(baseline: number, eventValue: number): number?
	if baseline <= 0 then
		return nil
	end
	return ((eventValue - baseline) / baseline) * 100
end

return LiveOpsCalendar
