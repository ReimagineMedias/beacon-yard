--!strict

-- First-time player experience rules for Beacon Yard.
-- It follows the five onboarding steps: Joined, FirstCoin, StartedDrill,
-- SurvivedDrill and FirstPurchase.
-- It only lets a saved step move forward and skips players who finished,
-- or who have already survived SKIP_AFTER_DRILLS drills (they know the game).
-- It picks which cue to show, and waits before the wrench hint.
-- It also finds the funnel step where the most players drop off.
-- This is the finished version of the ftue challenge.

local Ftue = {}

Ftue.STEPS = { "Joined", "FirstCoin", "StartedDrill", "SurvivedDrill", "FirstPurchase" }
Ftue.COMPLETE_STEP = #Ftue.STEPS
-- A player with this many drills played needs no guide, whatever step they saved.
Ftue.SKIP_AFTER_DRILLS = 3

export type CueKind = "none" | "pad_beam" | "beacon_beam" | "wrench_hint" | "shop_highlight"

export type StepCount = {
	step: string,
	players: number,
}

-- Returns the 1-based index of a step name, or 0 if unknown.
function Ftue.stepIndex(stepName: string): number
	return table.find(Ftue.STEPS, stepName) or 0
end

-- True when the player has finished onboarding, or (when `drills` is given)
-- has played SKIP_AFTER_DRILLS drills or more.
function Ftue.shouldSkip(savedStep: number, drills: number?): boolean
	if drills ~= nil and drills >= Ftue.SKIP_AFTER_DRILLS then
		return true
	end
	return savedStep >= Ftue.COMPLETE_STEP
end

-- Returns (newIndex, true) only when stepName is valid and ahead of savedStep.
function Ftue.advance(savedStep: number, stepName: string): (number, boolean)
	local index = Ftue.stepIndex(stepName)
	if index <= 0 or index <= savedStep then
		return savedStep, false
	end
	return index, true
end

-- Which cue to show a player at `savedStep`. Step 3 waits for `hintDelay`.
function Ftue.activeCue(savedStep: number, elapsedSeconds: number, hintDelay: number): CueKind
	if savedStep < 1 or Ftue.shouldSkip(savedStep) then
		return "none"
	end
	if savedStep == 1 then
		return "pad_beam"
	elseif savedStep == 2 then
		return "beacon_beam"
	elseif savedStep == 3 then
		return if elapsedSeconds >= hintDelay then "wrench_hint" else "none"
	elseif savedStep == 4 then
		return "shop_highlight"
	end
	return "none"
end

-- Returns the step with the largest relative drop from the step before it,
-- and that drop (0..1). Ties pick the earlier step. Returns (nil, 0) if
-- there are fewer than 2 steps or no step has a non-zero previous count.
function Ftue.biggestLeak(funnel: { StepCount }): (string?, number)
	if #funnel < 2 then
		return nil, 0
	end
	local worstStep: string? = nil
	local worstDrop = -1
	for i = 2, #funnel do
		local prev = funnel[i - 1].players
		local curr = funnel[i].players
		if prev > 0 then
			local drop = 1 - (curr / prev)
			if drop > worstDrop then
				worstDrop = drop
				worstStep = funnel[i].step
			end
		end
	end
	if worstStep == nil then
		return nil, 0
	end
	return worstStep, worstDrop
end

return Ftue
