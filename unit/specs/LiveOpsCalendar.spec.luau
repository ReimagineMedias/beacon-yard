--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LiveOpsCalendar = require(ReplicatedStorage.Shared.LiveOpsCalendar)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local DEFAULT_MULT = 2
local MAX_MULT = 5

local function gate(stagedTested: boolean, killSwitchKey: string, rollbackPlan: boolean, kpiTarget: string)
	return {
		stagedTested = stagedTested,
		killSwitchKey = killSwitchKey,
		rollbackPlan = rollbackPlan,
		kpiTarget = kpiTarget,
	}
end

describe("LiveOpsCalendar.isBeatActive", function()
	local weekend: LiveOpsCalendar.EventBeat = { id = "scrap-rush-w3", enabled = true, startsAt = 1000, endsAt = 2000 }

	it("is off before startsAt", function()
		expect(LiveOpsCalendar.isBeatActive(weekend, 999)).toBe(false)
	end)

	it("includes startsAt", function()
		expect(LiveOpsCalendar.isBeatActive(weekend, 1000)).toBe(true)
	end)

	it("is on inside the window", function()
		expect(LiveOpsCalendar.isBeatActive(weekend, 1500)).toBe(true)
	end)

	it("excludes endsAt", function()
		expect(LiveOpsCalendar.isBeatActive(weekend, 2000)).toBe(false)
	end)

	it("stays off when disabled", function()
		local beat: LiveOpsCalendar.EventBeat = { id = "off", enabled = false, startsAt = 1000, endsAt = 2000 }
		expect(LiveOpsCalendar.isBeatActive(beat, 1500)).toBe(false)
	end)

	it("never activates an inverted window", function()
		local beat: LiveOpsCalendar.EventBeat = { id = "bad", enabled = true, startsAt = 2000, endsAt = 1000 }
		expect(LiveOpsCalendar.isBeatActive(beat, 1500)).toBe(false)
	end)
end)

describe("LiveOpsCalendar.resolveMultiplier", function()
	it("returns 1 unless enabled is boolean true", function()
		expect(LiveOpsCalendar.resolveMultiplier(false, 3, DEFAULT_MULT, MAX_MULT)).toBe(1)
		expect(LiveOpsCalendar.resolveMultiplier("true", 3, DEFAULT_MULT, MAX_MULT)).toBe(1)
	end)

	it("clamps high values to the max", function()
		expect(LiveOpsCalendar.resolveMultiplier(true, 99, DEFAULT_MULT, MAX_MULT)).toBe(MAX_MULT)
	end)

	it("clamps low values to 1", function()
		expect(LiveOpsCalendar.resolveMultiplier(true, 0.25, DEFAULT_MULT, MAX_MULT)).toBe(1)
	end)

	it("falls back to the default for NaN, infinity and non-numbers", function()
		expect(LiveOpsCalendar.resolveMultiplier(true, 0 / 0, DEFAULT_MULT, MAX_MULT)).toBe(DEFAULT_MULT)
		expect(LiveOpsCalendar.resolveMultiplier(true, math.huge, DEFAULT_MULT, MAX_MULT)).toBe(DEFAULT_MULT)
		expect(LiveOpsCalendar.resolveMultiplier(true, "2", DEFAULT_MULT, MAX_MULT)).toBe(DEFAULT_MULT)
	end)

	it("passes a valid value through", function()
		expect(LiveOpsCalendar.resolveMultiplier(true, 3, DEFAULT_MULT, MAX_MULT)).toBe(3)
	end)
end)

describe("LiveOpsCalendar.hasOverlap", function()
	it("does not count back-to-back beats", function()
		local beats: { LiveOpsCalendar.EventBeat } = {
			{ id = "w1", enabled = true, startsAt = 100, endsAt = 200 },
			{ id = "w2", enabled = true, startsAt = 200, endsAt = 300 },
		}
		expect(LiveOpsCalendar.hasOverlap(beats)).toBe(false)
	end)

	it("detects overlapping enabled beats", function()
		local beats: { LiveOpsCalendar.EventBeat } = {
			{ id = "w1", enabled = true, startsAt = 100, endsAt = 250 },
			{ id = "w2", enabled = true, startsAt = 200, endsAt = 300 },
		}
		expect(LiveOpsCalendar.hasOverlap(beats)).toBe(true)
	end)

	it("ignores disabled beats", function()
		local beats: { LiveOpsCalendar.EventBeat } = {
			{ id = "w1", enabled = true, startsAt = 100, endsAt = 250 },
			{ id = "w2", enabled = false, startsAt = 200, endsAt = 300 },
		}
		expect(LiveOpsCalendar.hasOverlap(beats)).toBe(false)
	end)
end)

describe("LiveOpsCalendar.qaGateReady", function()
	it("passes a complete gate", function()
		local ok, reason = LiveOpsCalendar.qaGateReady(gate(true, "scrap_rush", true, "D7 +3pp"))
		expect(ok).toBe(true)
		expect(reason).toBe("ready")
	end)

	it("fails on untested staging", function()
		local ok, reason = LiveOpsCalendar.qaGateReady(gate(false, "scrap_rush", true, "D7 +3pp"))
		expect(ok).toBe(false)
		expect(reason).toBe("staging")
	end)

	it("fails on a blank kill switch key", function()
		local ok, reason = LiveOpsCalendar.qaGateReady(gate(true, "", true, "D7 +3pp"))
		expect(ok).toBe(false)
		expect(reason).toBe("kill_switch")
	end)

	it("fails on a missing rollback plan", function()
		local ok, reason = LiveOpsCalendar.qaGateReady(gate(true, "scrap_rush", false, "D7 +3pp"))
		expect(ok).toBe(false)
		expect(reason).toBe("rollback")
	end)

	it("fails on a blank kpi target", function()
		local ok, reason = LiveOpsCalendar.qaGateReady(gate(true, "scrap_rush", true, ""))
		expect(ok).toBe(false)
		expect(reason).toBe("kpi")
	end)
end)

describe("LiveOpsCalendar.kpiLiftPercent", function()
	it("computes a positive lift", function()
		expect(LiveOpsCalendar.kpiLiftPercent(20, 25)).toBeCloseTo(25, 6)
	end)

	it("returns nil for a non-positive baseline", function()
		expect(LiveOpsCalendar.kpiLiftPercent(0, 10)).toBeNil()
		expect(LiveOpsCalendar.kpiLiftPercent(-5, 10)).toBeNil()
	end)
end)
