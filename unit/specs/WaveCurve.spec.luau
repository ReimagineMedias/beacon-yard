--!strict

-- Combat breakpoints, wave curves and telemetry bands.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local WaveCurve = require(ReplicatedStorage.Shared.WaveCurve)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("WaveCurve.hitsToKill", function()
	it("rounds up and shows the 34 vs 33 breakpoint", function()
		expect(WaveCurve.hitsToKill(100, 34)).toBe(3)
		expect(WaveCurve.hitsToKill(100, 33)).toBe(4)
		expect(WaveCurve.hitsToKill(68, 34)).toBe(2)
		expect(WaveCurve.hitsToKill(100, 15)).toBe(7)
		expect(WaveCurve.hitsToKill(100, 10)).toBe(10)
	end)

	it("handles zero health and non-positive damage", function()
		expect(WaveCurve.hitsToKill(0, 34)).toBe(0)
		expect(WaveCurve.hitsToKill(100, 0)).toBe(math.huge)
	end)
end)

describe("WaveCurve.minTtkSeconds", function()
	it("lands the first hit at t = 0", function()
		expect(WaveCurve.minTtkSeconds(100, 34, 0.4)).toBeCloseTo(0.8, 4)
		expect(WaveCurve.minTtkSeconds(68, 34, 0.4)).toBeCloseTo(0.4, 4)
		expect(WaveCurve.minTtkSeconds(100, 15, 1.0)).toBeCloseTo(6.0, 4)
		expect(WaveCurve.minTtkSeconds(30, 34, 0.4)).toBeCloseTo(0.0, 4)
	end)
end)

describe("WaveCurve.waveSpec", function()
	it("starts wave 1 solo at the baseline", function()
		local w1 = WaveCurve.waveSpec(1, 1)
		expect(w1.isBreather).toBe(false)
		expect(w1.drones).toBe(1)
		expect(w1.crawlers).toBe(1)
		expect(w1.droneSpeed).toBeCloseTo(12, 4)
	end)

	it("escalates and scales with player count", function()
		local solo = WaveCurve.waveSpec(2, 1)
		local squad = WaveCurve.waveSpec(2, 5)
		expect(solo.isBreather).toBe(false)
		expect(solo.crawlers).toBe(2)
		expect(solo.droneSpeed).toBeCloseTo(12.5, 4)
		expect(squad.crawlers).toBe(4)
		expect(squad.crawlers).toBeGreaterThan(solo.crawlers)
	end)

	it("makes every third wave a breather", function()
		local w3 = WaveCurve.waveSpec(3, 4)
		expect(w3.isBreather).toBe(true)
		expect(w3.drones).toBe(1)
		expect(w3.crawlers).toBe(2)
		expect(w3.droneSpeed).toBeCloseTo(WaveCurve.BASE_DRONE_SPEED, 4)
	end)

	it("respects the caps at high waves", function()
		local high = WaveCurve.waveSpec(20, 20)
		expect(high.drones).toBe(WaveCurve.MAX_DRONES)
		expect(high.crawlers).toBe(WaveCurve.MAX_CRAWLERS)
		expect(high.droneSpeed).toBeCloseTo(WaveCurve.MAX_DRONE_SPEED, 4)
		expect(high.droneSpeed).toBeLessThan(WaveCurve.BASE_WALK_SPEED)
	end)
end)

describe("WaveCurve.classifyTelemetry", function()
	it("is too hard when survival is low", function()
		local summary = { survivalRate = 0.42, medianDeathSeconds = 18 }
		expect(WaveCurve.classifyTelemetry(summary, 0.6, 0.8)).toBe("too_hard")
	end)

	it("is too hard when deaths spike early", function()
		local summary = { survivalRate = 0.72, medianDeathSeconds = 7 }
		expect(WaveCurve.classifyTelemetry(summary, 0.6, 0.8)).toBe("too_hard")
	end)

	it("is too easy when survival is high", function()
		local summary = { survivalRate = 0.91, medianDeathSeconds = 30 }
		expect(WaveCurve.classifyTelemetry(summary, 0.6, 0.8)).toBe("too_easy")
	end)

	it("is in band otherwise", function()
		local summary = { survivalRate = 0.72, medianDeathSeconds = 22 }
		expect(WaveCurve.classifyTelemetry(summary, 0.6, 0.8)).toBe("in_band")
		expect(WaveCurve.classifyTelemetry({ survivalRate = 0.72 }, 0.6, 0.8)).toBe("in_band")
	end)
end)
