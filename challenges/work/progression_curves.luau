--!strict

-- Starts from m14-ship.
-- Learner file. Pure-Luau progression curves, pacing checks and
-- Rebuild the Yard prestige rules, with no Roblox services.
-- Do not edit progression-design.luau.
--
--   stepCost(tier, base, growth, mode) returns the cost for 1-based tier:
--     "linear": base + growth * (tier - 1)
--     "poly":   math.floor(base * (tier ^ growth) + 0.5)
--     "exp":    math.floor(base * (growth ^ (tier - 1)) + 0.5)
--
--   cumulativeThresholds(count, base, growth, mode) returns a list of
--   length count where entry i is the sum of stepCost(1..i).
--
--   minutesToUnlock(cost, coinsPerRound, roundSeconds) computes
--   coinsPerMinute = coinsPerRound / (roundSeconds / 60) and returns
--   cost / coinsPerMinute.
--
--   checkPacing(costs, maxRatio) checks that costs is strictly increasing
--   (costs[i] > costs[i - 1]) and that no step jumps more than maxRatio
--   over the previous step (costs[i] / costs[i - 1] <= maxRatio).
--   Returns (true, nil) when all tiers pass, else (false, firstBadTier).
--
--   canPrestige(profile, requiredTier) returns true iff
--   profile.wrenchTier >= requiredTier.
--
--   applyPrestige(profile, requiredTier) returns false without mutating
--   profile if not canPrestige(profile, requiredTier). Otherwise it:
--     - sets profile.coins = 0, profile.wrenchTier = 0, profile.shieldTier = 0
--     - increments profile.prestigeCount by 1
--     - appends "Rebuild_" .. tostring(profile.prestigeCount) to profile.markers
--     - leaves onboardingStep, speedPassOwned and recentPurchaseIds untouched
--     - returns true.

export type CurveMode = "linear" | "poly" | "exp"

export type ProgressionProfile = {
	coins: number,
	wrenchTier: number,
	shieldTier: number,
	prestigeCount: number,
	markers: { string },
	onboardingStep: number,
	speedPassOwned: boolean,
	recentPurchaseIds: { string },
}

local ProgressionCurves = {}

function ProgressionCurves.stepCost(tier: number, base: number, growth: number, mode: CurveMode): number
	return 0
end

function ProgressionCurves.cumulativeThresholds(
	count: number,
	base: number,
	growth: number,
	mode: CurveMode
): { number }
	return {}
end

function ProgressionCurves.minutesToUnlock(cost: number, coinsPerRound: number, roundSeconds: number): number
	return 0
end

function ProgressionCurves.checkPacing(costs: { number }, maxRatio: number): (boolean, number?)
	return false, 1
end

function ProgressionCurves.canPrestige(profile: ProgressionProfile, requiredTier: number): boolean
	return false
end

function ProgressionCurves.applyPrestige(profile: ProgressionProfile, requiredTier: number): boolean
	return false
end

return ProgressionCurves
