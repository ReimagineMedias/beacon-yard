--!strict

-- The procedural wrench swing: rest, wind-up, strike, return.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local SwingArc = require(ReplicatedStorage.Shared.SwingArc)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local timing: SwingArc.Timing = { windUp = 0.08, strike = 0.12, recover = 0.15 }
local ARC = 1

describe("SwingArc.duration", function()
	it("adds the three parts", function()
		expect(SwingArc.duration(timing)).toBeCloseTo(0.35, 5)
	end)
end)

describe("SwingArc.angle", function()
	it("starts and ends at rest", function()
		expect(SwingArc.angle(timing, ARC, 0)).toBe(0)
		expect(SwingArc.angle(timing, ARC, -1)).toBe(0)
		expect(SwingArc.angle(timing, ARC, SwingArc.duration(timing))).toBeCloseTo(0, 5)
		expect(SwingArc.angle(timing, ARC, 5)).toBe(0)
	end)

	it("pulls back in the wind-up", function()
		expect(SwingArc.angle(timing, ARC, 0.04)).toBeGreaterThan(0)
		expect(SwingArc.angle(timing, ARC, 0.08)).toBeCloseTo(SwingArc.WINDUP_SHARE * ARC, 5)
	end)

	it("sweeps to the full arc at the end of the strike", function()
		expect(SwingArc.angle(timing, ARC, 0.14)).toBeLessThan(0.35)
		expect(SwingArc.angle(timing, ARC, 0.2)).toBeCloseTo(-ARC, 5)
	end)

	it("returns toward rest", function()
		local early = SwingArc.angle(timing, ARC, 0.25)
		local late = SwingArc.angle(timing, ARC, 0.33)
		expect(early).toBeLessThan(0)
		expect(late).toBeGreaterThan(early)
	end)

	it("scales with the arc (reduced motion uses a smaller one)", function()
		local full = SwingArc.angle(timing, 1, 0.2)
		local small = SwingArc.angle(timing, 0.25, 0.2)
		expect(small).toBeCloseTo(full * 0.25, 5)
	end)
end)
