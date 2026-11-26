--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Pure FTUE state machine and funnel rules for Beacon Yard.
-- Do not edit ftue.luau.
--
-- Mirrors Analytics.luau's five onboarding steps:
--   1 Joined -> 2 FirstCoin -> 3 StartedDrill -> 4 SurvivedDrill -> 5 FirstPurchase
-- Server code feeds saved onboardingStep and elapsed seconds so every skip,
-- out-of-order completion and timed hint rule can be tested in isolation.

local Ftue = {}

Ftue.STEPS = { "Joined", "FirstCoin", "StartedDrill", "SurvivedDrill", "FirstPurchase" }
Ftue.COMPLETE_STEP = #Ftue.STEPS

export type CueKind = "none" | "pad_beam" | "beacon_beam" | "wrench_hint" | "shop_highlight"

export type StepCount = {
	step: string,
	players: number,
}

-- Returns the 1-based index of a step name, or 0 if unknown.
function Ftue.stepIndex(stepName: string): number
	return 0
end

-- True when the player has finished onboarding and should skip all FTUE cues.
function Ftue.shouldSkip(savedStep: number): boolean
	return false
end

-- Monotonic advance: if stepName is valid and strictly ahead of savedStep,
-- returns (newIndex, true). Otherwise returns (savedStep, false).
function Ftue.advance(savedStep: number, stepName: string): (number, boolean)
	return savedStep, false
end

-- Which visual cue to show a player currently at `savedStep`:
--   completed (>= COMPLETE_STEP) or invalid (< 1) -> "none"
--   step 1 (Joined): "pad_beam" immediately
--   step 2 (FirstCoin): "beacon_beam" immediately
--   step 3 (StartedDrill): "wrench_hint" only once elapsedSeconds >= hintDelay, else "none"
--   step 4 (SurvivedDrill): "shop_highlight" immediately
function Ftue.activeCue(savedStep: number, elapsedSeconds: number, hintDelay: number): CueKind
	return "none"
end

-- Given ordered funnel counts (e.g. { {step="Joined", players=1000}, ... }),
-- returns the step name with the largest relative drop-off from the previous
-- step (1 - current / previous), and that drop rate (0..1). Ties pick the
-- earlier step. Returns (nil, 0) if fewer than 2 steps or previous is 0.
function Ftue.biggestLeak(funnel: { StepCount }): (string?, number)
	return nil, 0
end

return Ftue
