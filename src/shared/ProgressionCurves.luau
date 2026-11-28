--!strict

-- Pure progression math: tier cost curves, cumulative thresholds,
-- minutes to unlock, a pacing check and the Rebuild the Yard prestige.
-- Designers use it to tune tiers, and the server uses it to rebuild a profile.
-- Prestige resets coins and tiers only. Onboarding, passes and receipts stay.
-- This is the finished version of the progression-design challenge.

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
	if mode == "linear" then
		return base + growth * (tier - 1)
	end
	if mode == "poly" then
		return math.floor(base * (tier ^ growth) + 0.5)
	end
	return math.floor(base * (growth ^ (tier - 1)) + 0.5)
end

function ProgressionCurves.cumulativeThresholds(
	count: number,
	base: number,
	growth: number,
	mode: CurveMode
): { number }
	local out: { number } = {}
	local total = 0
	for tier = 1, count do
		total += ProgressionCurves.stepCost(tier, base, growth, mode)
		table.insert(out, total)
	end
	return out
end

function ProgressionCurves.minutesToUnlock(cost: number, coinsPerRound: number, roundSeconds: number): number
	local coinsPerMinute = coinsPerRound / (roundSeconds / 60)
	return cost / coinsPerMinute
end

function ProgressionCurves.checkPacing(costs: { number }, maxRatio: number): (boolean, number?)
	for index = 2, #costs do
		local prev = costs[index - 1]
		local current = costs[index]
		if prev <= 0 or current <= prev or (current / prev) > maxRatio then
			return false, index
		end
	end
	return true, nil
end

function ProgressionCurves.canPrestige(profile: ProgressionProfile, requiredTier: number): boolean
	return profile.wrenchTier >= requiredTier
end

function ProgressionCurves.applyPrestige(profile: ProgressionProfile, requiredTier: number): boolean
	if not ProgressionCurves.canPrestige(profile, requiredTier) then
		return false
	end
	profile.coins = 0
	profile.wrenchTier = 0
	profile.shieldTier = 0
	profile.prestigeCount += 1
	table.insert(profile.markers, "Rebuild_" .. tostring(profile.prestigeCount))
	return true
end

return ProgressionCurves
