--!strict

-- The economy maths: expected value, daily income, the 30-day simulation
-- and the health bands. Only pad pickups scale with the event multiplier.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local EconomySim = require(ReplicatedStorage.Shared.EconomySim)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local regular: EconomySim.Archetype = {
	drills = 10,
	padsPerDrill = 4,
	crawlersPerDrill = 1,
	shieldsPerDay = 1,
}

local normalRates: EconomySim.Rates = {
	coinValue = 5,
	survivalBonus = 10,
	crawlerBounty = 8,
	eventMultiplier = 1,
}

local rushRates: EconomySim.Rates = {
	coinValue = 5,
	survivalBonus = 10,
	crawlerBounty = 8,
	eventMultiplier = 2,
}

local economy: EconomySim.EconomyConfig = {
	rates = normalRates,
	repairPerDrill = 10,
	shieldPrice = 40,
	upgrades = { 25, 80, 150, 260, 420, 680, 1050, 1600, 1800 },
}

local bands: EconomySim.TargetBands = {
	minBalance = 100,
	maxBalance = 2000,
	minSinkRatio = 0.70,
	maxUpkeepShare = 0.5,
}

describe("EconomySim.expectedValue", function()
	it("sums chance times value for the baseline drops", function()
		local drops: { EconomySim.Outcome } = {
			{ name = "ScrapBolt", chance = 0.70, value = 5 },
			{ name = "CopperCoil", chance = 0.20, value = 15 },
			{ name = "BeaconCore", chance = 0.10, value = 30 },
		}
		expect(EconomySim.expectedValue(drops)).toBeCloseTo(9.5, 4)
	end)

	it("counts a rare event drop", function()
		local drops: { EconomySim.Outcome } = {
			{ name = "ScrapBolt", chance = 0.68, value = 5 },
			{ name = "CopperCoil", chance = 0.20, value = 15 },
			{ name = "BeaconCore", chance = 0.10, value = 30 },
			{ name = "GoldenRotor", chance = 0.02, value = 500 },
		}
		expect(EconomySim.expectedValue(drops)).toBeCloseTo(19.4, 4)
	end)

	it("is zero for no outcomes", function()
		expect(EconomySim.expectedValue({})).toBe(0)
	end)
end)

describe("EconomySim.dailySource", function()
	it("pays 10 drills at 38 coins each on a normal day", function()
		expect(EconomySim.dailySource(regular, normalRates)).toBeCloseTo(380, 4)
	end)

	it("doubles only the pad pickups during a rush", function()
		expect(EconomySim.dailySource(regular, rushRates)).toBeCloseTo(580, 4)
	end)
end)

describe("EconomySim.simulateDays", function()
	it("reaches the expected totals after 30 days", function()
		local sim = EconomySim.simulateDays(regular, economy, 30)
		expect(sim.totalEarned).toBeCloseTo(11400, 4)
		expect(sim.totalSpent).toBeCloseTo(10265, 4)
		expect(sim.balance).toBeCloseTo(1135, 4)
		expect(sim.upgradesBought).toBe(9)
	end)

	it("counts repairs and shields as upkeep", function()
		local sim = EconomySim.simulateDays(regular, economy, 30)
		expect(sim.upkeepSpent).toBeCloseTo(30 * 140, 4)
	end)

	it("reports the sink ratio as spent over earned", function()
		local sim = EconomySim.simulateDays(regular, economy, 30)
		expect(sim.sinkRatio).toBeCloseTo(10265 / 11400, 4)
	end)

	it("returns zeros for zero days", function()
		local sim = EconomySim.simulateDays(regular, economy, 0)
		expect(sim.totalEarned).toBe(0)
		expect(sim.sinkRatio).toBe(0)
		expect(sim.upgradesBought).toBe(0)
	end)
end)

describe("EconomySim.inTargetBands", function()
	it("passes a healthy simulation", function()
		local sim = EconomySim.simulateDays(regular, economy, 30)
		local ok, reason = EconomySim.inTargetBands(sim, bands)
		expect(ok).toBe(true)
		expect(reason).toBe("ok")
	end)

	it("flags inflation when too little is spent", function()
		local ok, reason = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 500,
			balance = 500,
			upgradesBought = 2,
			sinkRatio = 0.50,
			upkeepSpent = 300,
		}, bands)
		expect(ok).toBe(false)
		expect(reason).toBe("inflation")
	end)

	it("flags a starved economy when upkeep takes too much of the income", function()
		local ok, reason = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 900,
			balance = 100,
			upgradesBought = 2,
			sinkRatio = 0.90,
			upkeepSpent = 600,
		}, bands)
		expect(ok).toBe(false)
		expect(reason).toBe("starved")
	end)

	it("treats a sink ratio near 1 with low upkeep as healthy", function()
		local ok, reason = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 980,
			balance = 120,
			upgradesBought = 2,
			sinkRatio = 0.98,
			upkeepSpent = 300,
		}, bands)
		expect(ok).toBe(true)
		expect(reason).toBe("ok")
	end)

	it("flags a balance above the maximum", function()
		local ok, reason = EconomySim.inTargetBands({
			totalEarned = 20000,
			totalSpent = 16000,
			balance = 4000,
			upgradesBought = 9,
			sinkRatio = 0.80,
			upkeepSpent = 5000,
		}, bands)
		expect(ok).toBe(false)
		expect(reason).toBe("balance-high")
	end)

	it("flags a balance below the minimum", function()
		local ok, reason = EconomySim.inTargetBands({
			totalEarned = 1000,
			totalSpent = 900,
			balance = 50,
			upgradesBought = 2,
			sinkRatio = 0.90,
			upkeepSpent = 300,
		}, bands)
		expect(ok).toBe(false)
		expect(reason).toBe("balance-low")
	end)
end)
