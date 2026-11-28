--!strict

-- SwingRelay: when a swing is relayed, and who gets it. The swinger never
-- does, and a real swing animation needs no relay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local SwingRelay = require(ReplicatedStorage.Shared.SwingRelay)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("SwingRelay.needed", function()
	it("is true only for the procedural arc (no animation asset)", function()
		expect(SwingRelay.needed(nil)).toBe(true)
		expect(SwingRelay.needed("an-animation-asset")).toBe(false)
	end)
end)

describe("SwingRelay.recipients", function()
	it("is everyone except the swinger, in order", function()
		expect(SwingRelay.recipients({ "ana", "bo", "cy" }, "bo")).toEqual({ "ana", "cy" })
	end)

	it("is empty when the swinger is alone", function()
		expect(SwingRelay.recipients({ "ana" }, "ana")).toHaveLength(0)
	end)

	it("never contains the swinger", function()
		expect(SwingRelay.recipients({ "ana", "bo" }, "ana")).never.toContain("ana")
	end)

	it("does not change the list it was given", function()
		local players = { "ana", "bo" }
		SwingRelay.recipients(players, "ana")
		expect(players).toEqual({ "ana", "bo" })
	end)
end)
