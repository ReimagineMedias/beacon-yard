--!strict

-- Zone lookup: inside, outside, and the smallest box wins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Zones = require(ReplicatedStorage.Shared.Zones)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local ZONES = {
	{ id = "Yard", center = { 0, 6, 0 }, size = { 96, 12, 96 } },
	{ id = "Shop", center = { 28, 4, 28 }, size = { 16, 8, 16 } },
}

describe("Zones.at", function()
	it("finds the zone around a point", function()
		expect(Zones.at(ZONES, Vector3.new(0, 3, 0))).toBe("Yard")
	end)

	it("prefers the smallest box that holds the point", function()
		expect(Zones.at(ZONES, Vector3.new(30, 3, 30))).toBe("Shop")
	end)

	it("counts the edge as inside", function()
		expect(Zones.at(ZONES, Vector3.new(36, 3, 28))).toBe("Shop")
	end)

	it("returns nil outside every zone", function()
		expect(Zones.at(ZONES, Vector3.new(500, 3, 0))).toBeNil()
	end)
end)
