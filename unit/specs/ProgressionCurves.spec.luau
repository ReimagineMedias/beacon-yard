--!strict

-- Progression curves: tier costs, cumulative thresholds, pacing checks
-- and the Rebuild the Yard prestige reset.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ProgressionCurves = require(ReplicatedStorage.Shared.ProgressionCurves)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function makeProfile(): ProgressionCurves.ProgressionProfile
	return {
		coins = 940,
		wrenchTier = 4,
		shieldTier = 2,
		prestigeCount = 0,
		markers = {},
		onboardingStep = 5,
		speedPassOwned = true,
		recentPurchaseIds = { "rcpt_001" },
	}
end

describe("ProgressionCurves.stepCost", function()
	it("grows linearly", function()
		expect(ProgressionCurves.stepCost(1, 100, 50, "linear")).toBe(100)
		expect(ProgressionCurves.stepCost(4, 100, 50, "linear")).toBe(250)
	end)

	it("rounds the polynomial curve", function()
		expect(ProgressionCurves.stepCost(5, 60, 1.5, "poly")).toBe(671)
	end)

	it("rounds the exponential curve", function()
		expect(ProgressionCurves.stepCost(3, 50, 1.6, "exp")).toBe(128)
	end)
end)

describe("ProgressionCurves.cumulativeThresholds", function()
	it("reproduces the ten-tier season table", function()
		expect(ProgressionCurves.cumulativeThresholds(10, 100, 50, "linear")).toEqual({
			100,
			250,
			450,
			700,
			1000,
			1350,
			1750,
			2200,
			2700,
			3250,
		})
	end)

	it("is empty for a count of zero", function()
		expect(ProgressionCurves.cumulativeThresholds(0, 100, 50, "linear")).toHaveLength(0)
	end)
end)

describe("ProgressionCurves.minutesToUnlock", function()
	it("divides the cost by coins per minute", function()
		expect(ProgressionCurves.minutesToUnlock(190, 38, 48)).toBeCloseTo(4.0, 4)
	end)
end)

describe("ProgressionCurves.checkPacing", function()
	it("passes smooth tiers", function()
		local ok, bad = ProgressionCurves.checkPacing({ 80, 150, 260, 420, 680 }, 2.2)
		expect(ok).toBe(true)
		expect(bad).toBeNil()
	end)

	it("catches a cost cliff", function()
		local ok, bad = ProgressionCurves.checkPacing({ 80, 150, 500, 800 }, 2.2)
		expect(ok).toBe(false)
		expect(bad).toBe(3)
	end)

	it("catches a non-increasing tier", function()
		local ok, bad = ProgressionCurves.checkPacing({ 80, 80, 160 }, 2.2)
		expect(ok).toBe(false)
		expect(bad).toBe(2)
	end)
end)

describe("ProgressionCurves prestige", function()
	it("is blocked before the required tier and leaves the profile alone", function()
		local profile = makeProfile()
		expect(ProgressionCurves.canPrestige(profile, 5)).toBe(false)
		expect(ProgressionCurves.applyPrestige(profile, 5)).toBe(false)
		expect(profile.coins).toBe(940)
		expect(profile.wrenchTier).toBe(4)
		expect(profile.prestigeCount).toBe(0)
		expect(profile.markers).toHaveLength(0)
	end)

	it("resets soft progress and keeps identity", function()
		local profile = makeProfile()
		profile.wrenchTier = 5
		expect(ProgressionCurves.canPrestige(profile, 5)).toBe(true)
		expect(ProgressionCurves.applyPrestige(profile, 5)).toBe(true)
		expect(profile.coins).toBe(0)
		expect(profile.wrenchTier).toBe(0)
		expect(profile.shieldTier).toBe(0)
		expect(profile.prestigeCount).toBe(1)
		expect(profile.markers).toEqual({ "Rebuild_1" })
		expect(profile.onboardingStep).toBe(5)
		expect(profile.speedPassOwned).toBe(true)
		expect(profile.recentPurchaseIds).toEqual({ "rcpt_001" })
	end)
end)
