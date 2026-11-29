--!strict

-- When an experiment may be called, and the interval it is called on.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ExperimentRules = require(ReplicatedStorage.Shared.ExperimentRules)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local WIN = { low = 1, high = 9 }
local FLAT = { low = -3, high = 4 }
local SAFE = { low = -1, high = 2 }
local HURT = { low = -9, high = -3 }

describe("ExperimentRules.decide", function()
	it("holds before the decision date, even with a clear win", function()
		expect(ExperimentRules.decide(900, 450, WIN, SAFE, true)).toBe("hold")
	end)

	it("holds while a group is under the minimum", function()
		expect(ExperimentRules.decide(449, 450, WIN, SAFE, false)).toBe("hold")
	end)

	it("may be called at exactly the minimum", function()
		expect(ExperimentRules.decide(450, 450, WIN, SAFE, false)).toBe("ship")
	end)

	it("reverts when the guardrail's best case is worse than -2 points", function()
		expect(ExperimentRules.decide(900, 450, WIN, HURT, false)).toBe("revert")
	end)

	it("does not revert when the guardrail's best case is -2 exactly", function()
		expect(ExperimentRules.decide(900, 450, WIN, { low = -9, high = -2 }, false)).toBe("ship")
	end)

	it("ships when the goal's worst case is above zero", function()
		expect(ExperimentRules.decide(900, 450, WIN, SAFE, false)).toBe("ship")
	end)

	it("keeps when the goal's worst case is zero or below", function()
		expect(ExperimentRules.decide(900, 450, FLAT, SAFE, false)).toBe("keep")
		expect(ExperimentRules.decide(900, 450, { low = 0, high = 8 }, SAFE, false)).toBe("keep")
	end)
end)

describe("ExperimentRules.ci", function()
	it("gives the variant minus the control in points", function()
		local interval = ExperimentRules.ci(50, 100, 60, 100)
		expect(interval.diff).toBeCloseTo(10, 5)
	end)

	it("is a 95% normal-approximation interval", function()
		local interval = ExperimentRules.ci(50, 100, 60, 100)
		-- se = sqrt(.5 * .5 / 100 + .6 * .4 / 100) = .07, margin = 1.96 * .07
		expect(interval.low).toBeCloseTo(10 - 13.72, 1)
		expect(interval.high).toBeCloseTo(10 + 13.72, 1)
	end)

	it("takes another z score", function()
		local interval = ExperimentRules.ci(50, 100, 60, 100, 1)
		expect(interval.high - interval.diff).toBeCloseTo(7, 1)
	end)

	it("narrows as the groups grow", function()
		local small = ExperimentRules.ci(50, 100, 60, 100)
		local large = ExperimentRules.ci(500, 1000, 600, 1000)
		expect(large.high - large.low).toBeLessThan(small.high - small.low)
	end)

	it("is wide open with no players", function()
		local interval = ExperimentRules.ci(0, 0, 0, 0)
		expect(interval.low).toBe(-100)
		expect(interval.high).toBe(100)
	end)

	it("is negative when the variant does worse", function()
		expect(ExperimentRules.ci(60, 100, 50, 100).diff).toBeCloseTo(-10, 5)
	end)
end)
