--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the unit-tests Level 3 challenge.
-- Three rules from the game, pulled out as pure functions: no services,
-- no players, no waiting. challenges/unit-tests.luau calls them with plain
-- numbers and strings. Do not edit that test.
-- trySpend copies DataService.trySpend. healthAfterHits is the wrench math
-- (Config.WRENCH_DAMAGE 34 on DRONE_MAX_HEALTH 100). nextPhase is the
-- RoundService order: Idle, Active, Cooldown, Idle.

local Rules = {}

export type Phase = "Idle" | "Active" | "Cooldown"
export type RoundEvent = "start" | "timeUp"

-- Returns whether the spend happened and the balance after it.
function Rules.trySpend(balance: number, amount: number): (boolean, number)
	if balance <= amount then
		return false, balance
	end
	return true, balance - amount
end

-- Health left after a number of equal hits. Never below 0.
function Rules.healthAfterHits(maxHealth: number, damage: number, hits: number): number
	return maxHealth - damage
end

-- The phase after an event. An event that does not apply leaves the phase alone.
function Rules.nextPhase(phase: Phase, event: RoundEvent): Phase
	if phase == "Idle" and event == "start" then
		return "Active"
	end
	if phase == "Active" and event == "timeUp" then
		return "Cooldown"
	end
	if phase == "Cooldown" and event == "timeUp" then
		return "Active"
	end
	return phase
end

return Rules
