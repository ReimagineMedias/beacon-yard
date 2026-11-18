--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Game design: Beacon Yard's onboarding funnel. STEPS lists the
-- first-session milestones in order. A tracker logs each step once per
-- player, with its 1-based number in STEPS, the way
-- AnalyticsService:LogOnboardingFunnelStepEvent expects. A repeat or an
-- unknown step logs nothing. The log function is passed in, so this file
-- never calls AnalyticsService itself.
-- Do not edit game-design.luau.

export type LogStep = (step: number, stepName: string) -> ()

export type Tracker = {
	reach: (stepName: string) -> (),
}

local Funnel = {}

Funnel.STEPS = { "joined", "first_coin", "drill_started", "first_purchase" }

function Funnel.new(log: LogStep): Tracker
	local tracker = {}
	function tracker.reach(stepName: string)
		log(1, stepName)
	end
	return tracker
end

return Funnel
