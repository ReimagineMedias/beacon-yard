--!strict

-- Starts from m14-ship.
-- Level 3 check for the progression-design lesson: curve formulas,
-- cumulative thresholds, pacing checks and Rebuild the Yard prestige
-- rules in work/progression_curves.luau. Pure Luau, no Roblox services.

type CurveMode = "linear" | "poly" | "exp"

type ProgressionProfile = {
	coins: number,
	wrenchTier: number,
	shieldTier: number,
	prestigeCount: number,
	markers: { string },
	onboardingStep: number,
	speedPassOwned: boolean,
	recentPurchaseIds: { string },
}

local ProgressionCurves = require(script.Parent:WaitForChild("work"):WaitForChild("progression_curves")) :: {
	stepCost: (tier: number, base: number, growth: number, mode: CurveMode) -> number,
	cumulativeThresholds: (count: number, base: number, growth: number, mode: CurveMode) -> { number },
	minutesToUnlock: (cost: number, coinsPerRound: number, roundSeconds: number) -> number,
	checkPacing: (costs: { number }, maxRatio: number) -> (boolean, number?),
	canPrestige: (profile: ProgressionProfile, requiredTier: number) -> boolean,
	applyPrestige: (profile: ProgressionProfile, requiredTier: number) -> boolean,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function sameNumbers(a: { number }, b: { number }): boolean
	if #a ~= #b then
		return false
	end
	for i, value in b do
		if a[i] ~= value then
			return false
		end
	end
	return true
end

return {
	name = "progression-design",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		expect(
			ctx,
			"step_linear",
			ProgressionCurves.stepCost(1, 100, 50, "linear") == 100
				and ProgressionCurves.stepCost(4, 100, 50, "linear") == 250,
			"linear base 100 growth 50 should give 100 at tier 1 and 250 at tier 4"
		)
		expect(
			ctx,
			"step_poly",
			ProgressionCurves.stepCost(5, 60, 1.5, "poly") == 671,
			"poly 60 * 5^1.5 rounded is 671, got " .. tostring(ProgressionCurves.stepCost(5, 60, 1.5, "poly"))
		)
		expect(
			ctx,
			"step_exp",
			ProgressionCurves.stepCost(3, 50, 1.6, "exp") == 128,
			"exp 50 * 1.6^2 is 128, got " .. tostring(ProgressionCurves.stepCost(3, 50, 1.6, "exp"))
		)

		local m7Tiers = { 100, 250, 450, 700, 1000, 1350, 1750, 2200, 2700, 3250 }
		local generated = ProgressionCurves.cumulativeThresholds(10, 100, 50, "linear")
		expect(
			ctx,
			"cumulative_matches_season_table",
			sameNumbers(generated, m7Tiers),
			"cumulativeThresholds(10, 100, 50, 'linear') must reproduce the 10-tier season table"
		)

		local mins = ProgressionCurves.minutesToUnlock(190, 38, 48)
		expect(
			ctx,
			"minutes_to_unlock",
			math.abs(mins - 4.0) < 1e-4,
			"190 coins at 38 per 48s (47.5/min) should take 4.0 min, got " .. tostring(mins)
		)

		local okSmooth, badSmooth = ProgressionCurves.checkPacing({ 80, 150, 260, 420, 680 }, 2.2)
		expect(ctx, "pacing_smooth_pass", okSmooth == true and badSmooth == nil, "smooth tiers should pass")

		local okCliff, badCliff = ProgressionCurves.checkPacing({ 80, 150, 500, 800 }, 2.2)
		expect(
			ctx,
			"pacing_cliff_caught",
			okCliff == false and badCliff == 3,
			"500/150 > 2.2 must fail at tier 3, got " .. tostring(badCliff)
		)

		local okFlat, badFlat = ProgressionCurves.checkPacing({ 80, 80, 160 }, 2.2)
		expect(ctx, "pacing_non_increasing_caught", okFlat == false and badFlat == 2, "non-increasing tier 2 must fail")

		local profile: ProgressionProfile = {
			coins = 940,
			wrenchTier = 4,
			shieldTier = 2,
			prestigeCount = 0,
			markers = {},
			onboardingStep = 5,
			speedPassOwned = true,
			recentPurchaseIds = { "rcpt_001" },
		}
		expect(
			ctx,
			"prestige_blocked_before_cap",
			ProgressionCurves.canPrestige(profile, 5) == false
				and ProgressionCurves.applyPrestige(profile, 5) == false
				and profile.coins == 940,
			"tier 4 cannot prestige when tier 5 is required, and profile stays untouched"
		)

		profile.wrenchTier = 5
		local rebuilt = ProgressionCurves.applyPrestige(profile, 5)
		expect(
			ctx,
			"prestige_resets_soft_keeps_identity",
			rebuilt == true
				and profile.coins == 0
				and profile.wrenchTier == 0
				and profile.shieldTier == 0
				and profile.prestigeCount == 1
				and #profile.markers == 1
				and profile.markers[1] == "Rebuild_1"
				and profile.onboardingStep == 5
				and profile.speedPassOwned == true
				and #profile.recentPurchaseIds == 1
				and profile.recentPurchaseIds[1] == "rcpt_001",
			"Rebuild resets soft fields, grants Rebuild_1, and preserves onboardingStep, SpeedPass and receipts"
		)
	end,
}
