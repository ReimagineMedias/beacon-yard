--!strict

-- The five-step FTUE: step lookup, skip, monotonic advance, cues and leaks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Ftue = require(ReplicatedStorage.Shared.FtueMachine)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Ftue constants", function()
	it("lists five steps and ends at the last", function()
		expect(Ftue.STEPS).toHaveLength(5)
		expect(Ftue.COMPLETE_STEP).toBe(5)
	end)
end)

describe("Ftue.stepIndex", function()
	it("maps step names to 1..5", function()
		expect(Ftue.stepIndex("Joined")).toBe(1)
		expect(Ftue.stepIndex("FirstCoin")).toBe(2)
		expect(Ftue.stepIndex("StartedDrill")).toBe(3)
		expect(Ftue.stepIndex("SurvivedDrill")).toBe(4)
		expect(Ftue.stepIndex("FirstPurchase")).toBe(5)
	end)

	it("returns 0 for unknown names", function()
		expect(Ftue.stepIndex("Unknown")).toBe(0)
	end)
end)

describe("Ftue.shouldSkip", function()
	it("skips players at or past the complete step", function()
		expect(Ftue.shouldSkip(0)).toBe(false)
		expect(Ftue.shouldSkip(4)).toBe(false)
		expect(Ftue.shouldSkip(5)).toBe(true)
		expect(Ftue.shouldSkip(7)).toBe(true)
	end)

	it("skips a player with three or more drills played", function()
		expect(Ftue.SKIP_AFTER_DRILLS).toBe(3)
		expect(Ftue.shouldSkip(1, 2)).toBe(false)
		expect(Ftue.shouldSkip(1, 3)).toBe(true)
		expect(Ftue.shouldSkip(0, 40)).toBe(true)
		expect(Ftue.shouldSkip(5, 0)).toBe(true)
		expect(Ftue.shouldSkip(2, nil)).toBe(false)
	end)
end)

describe("Ftue.advance", function()
	it("moves forward and logs", function()
		local nextStep, logged = Ftue.advance(1, "FirstCoin")
		expect(nextStep).toBe(2)
		expect(logged).toBe(true)
	end)

	it("allows skipping forward", function()
		local step, logged = Ftue.advance(1, "StartedDrill")
		expect(step).toBe(3)
		expect(logged).toBe(true)
	end)

	it("rejects earlier, repeated and unknown steps", function()
		local backStep, backLogged = Ftue.advance(3, "FirstCoin")
		local sameStep, sameLogged = Ftue.advance(3, "StartedDrill")
		local badStep, badLogged = Ftue.advance(3, "NotAStep")
		expect(backStep).toBe(3)
		expect(backLogged).toBe(false)
		expect(sameStep).toBe(3)
		expect(sameLogged).toBe(false)
		expect(badStep).toBe(3)
		expect(badLogged).toBe(false)
	end)
end)

describe("Ftue.activeCue", function()
	it("shows steps 1, 2 and 4 cues immediately", function()
		expect(Ftue.activeCue(1, 0, 10)).toBe("pad_beam")
		expect(Ftue.activeCue(2, 0, 10)).toBe("beacon_beam")
		expect(Ftue.activeCue(4, 0, 10)).toBe("shop_highlight")
	end)

	it("waits for the hint delay on step 3", function()
		expect(Ftue.activeCue(3, 4, 10)).toBe("none")
		expect(Ftue.activeCue(3, 9.9, 10)).toBe("none")
		expect(Ftue.activeCue(3, 10, 10)).toBe("wrench_hint")
		expect(Ftue.activeCue(3, 18, 10)).toBe("wrench_hint")
	end)

	it("shows nothing for veterans or unloaded profiles", function()
		expect(Ftue.activeCue(5, 30, 10)).toBe("none")
		expect(Ftue.activeCue(0, 30, 10)).toBe("none")
	end)
end)

describe("Ftue.biggestLeak", function()
	it("finds the worst drop", function()
		local step, rate = Ftue.biggestLeak({
			{ step = "Joined", players = 1000 },
			{ step = "FirstCoin", players = 850 },
			{ step = "StartedDrill", players = 425 },
			{ step = "SurvivedDrill", players = 340 },
			{ step = "FirstPurchase", players = 238 },
		})
		expect(step).toBe("StartedDrill")
		expect(rate).toBeCloseTo(0.5, 4)
	end)

	it("reports no leak for fewer than 2 steps", function()
		local step, rate = Ftue.biggestLeak({ { step = "Joined", players = 500 } })
		expect(step).toBeNil()
		expect(rate).toBe(0)
	end)

	it("reports no leak when every previous count is 0", function()
		local step, rate = Ftue.biggestLeak({
			{ step = "Joined", players = 0 },
			{ step = "FirstCoin", players = 0 },
		})
		expect(step).toBeNil()
		expect(rate).toBe(0)
	end)

	it("picks the earlier step on a tie", function()
		local step = Ftue.biggestLeak({
			{ step = "Joined", players = 100 },
			{ step = "FirstCoin", players = 50 },
			{ step = "StartedDrill", players = 25 },
		})
		expect(step).toBe("FirstCoin")
	end)
end)
