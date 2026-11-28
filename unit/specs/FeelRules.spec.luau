--!strict

-- Hit feedback is planned from the server reply, once per hit id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Feel = require(ReplicatedStorage.Shared.FeelRules)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("FeelRules.planHitFeedback", function()
	it("fires nothing on a rejected swing", function()
		local tracker = Feel.newTracker()
		local plan =
			Feel.planHitFeedback(tracker, { outcome = "rejected", hitId = 1, damage = 34, target = "Drone" }, false)
		expect(plan.playConfirm).toBe(false)
		expect(plan.hitStopSeconds).toBe(0)
		expect(plan.shakeAmplitude).toBe(0)
		expect(plan.damageText).toBeNil()
		expect(plan.playLayeredClang).toBe(false)
	end)

	it("fires nothing on a miss", function()
		local tracker = Feel.newTracker()
		local plan = Feel.planHitFeedback(tracker, { outcome = "miss", hitId = 2, damage = 0, target = nil }, false)
		expect(plan.playConfirm).toBe(false)
		expect(plan.hitStopSeconds).toBe(0)
		expect(plan.shakeAmplitude).toBe(0)
	end)

	it("plans a confirmed drone hit", function()
		local tracker = Feel.newTracker()
		local plan =
			Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 10, damage = 34, target = "Drone" }, false)
		expect(plan.playConfirm).toBe(true)
		expect(plan.hitStopSeconds).toBeCloseTo(Feel.DEFAULT_HITSTOP_SECONDS, 4)
		expect(plan.hitStopSeconds).toBeLessThanOrEqual(Feel.MAX_HITSTOP_SECONDS)
		expect(plan.shakeAmplitude).toBeCloseTo(0.45, 4)
		expect(plan.damageText).toBe("-34")
		expect(plan.playLayeredClang).toBe(true)
	end)

	it("never fires twice for the same hit id", function()
		local tracker = Feel.newTracker()
		local hit: Feel.ServerHitResult = { outcome = "hit", hitId = 10, damage = 34, target = "Drone" }
		Feel.planHitFeedback(tracker, hit, false)
		local dup = Feel.planHitFeedback(tracker, hit, false)
		expect(dup.playConfirm).toBe(false)
		expect(dup.hitStopSeconds).toBe(0)
		expect(dup.shakeAmplitude).toBe(0)
		expect(dup.playLayeredClang).toBe(false)
	end)

	it("uses the lighter shake for a crawler", function()
		local tracker = Feel.newTracker()
		local plan =
			Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 11, damage = 34, target = "Crawler" }, false)
		expect(plan.playConfirm).toBe(true)
		expect(plan.shakeAmplitude).toBeCloseTo(0.3, 4)
		expect(plan.damageText).toBe("-34")
	end)

	it("keeps confirm, text and clang but drops shake and hit stop under reduced motion", function()
		local tracker = Feel.newTracker()
		local plan = Feel.planHitFeedback(tracker, { outcome = "hit", hitId = 12, damage = 34, target = "Drone" }, true)
		expect(plan.playConfirm).toBe(true)
		expect(plan.hitStopSeconds).toBe(0)
		expect(plan.shakeAmplitude).toBe(0)
		expect(plan.damageText).toBe("-34")
		expect(plan.playLayeredClang).toBe(true)
	end)
end)

describe("FeelRules.shakeEnvelope", function()
	it("decays from the amplitude at t = 0", function()
		local e0 = Feel.shakeEnvelope(0.45, 0, false)
		local eMid = Feel.shakeEnvelope(0.45, 0.1, false)
		expect(e0).toBeCloseTo(0.45, 4)
		expect(eMid).toBeGreaterThan(0)
		expect(eMid).toBeLessThan(e0)
	end)

	it("is 0 under reduced motion", function()
		expect(Feel.shakeEnvelope(0.45, 0.05, true)).toBe(0)
	end)

	it("is 0 before the hit", function()
		expect(Feel.shakeEnvelope(0.45, -0.1, false)).toBe(0)
	end)
end)

describe("FeelRules.jitterPitch", function()
	it("maps the roll across base * (1 +/- spread)", function()
		expect(Feel.jitterPitch(0.8, 0.08, 0)).toBeCloseTo(0.8 * 0.92, 4)
		expect(Feel.jitterPitch(0.8, 0.08, 0.5)).toBeCloseTo(0.8, 4)
		expect(Feel.jitterPitch(0.8, 0.08, 1)).toBeCloseTo(0.8 * 1.08, 4)
	end)

	it("clamps an out-of-range roll", function()
		expect(Feel.jitterPitch(0.8, 0.08, 5)).toBeCloseTo(Feel.jitterPitch(0.8, 0.08, 1), 4)
	end)
end)
