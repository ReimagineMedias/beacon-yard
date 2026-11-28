--!strict

-- The greybox layout plays: BlockoutCheck passes, spawn sits in the
-- WestApron looking at the beacon, and the passages are the lesson's widths.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ZoneLayout = require(ReplicatedStorage.Shared.ZoneLayout)
local BlockoutCheck = require(ReplicatedStorage.Shared.BlockoutCheck)
local Zones = require(ReplicatedStorage.Shared.Zones)
local Content = require(ReplicatedStorage.Shared.Content)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("ZoneLayout", function()
	it("passes every blockout rule", function()
		local result = BlockoutCheck.validateBlockout(ZoneLayout.blockout())
		expect(result.reasons).toEqual({})
		expect(result.ok).toBe(true)
	end)

	it("has the three zones and the lesson's passage widths", function()
		local ids = {}
		for _, zone in ZoneLayout.zones do
			table.insert(ids, zone.id)
		end
		expect(ids).toEqual({ "WestApron", "CentralYard", "NorthVault" })
		expect(ZoneLayout.links[1].width).toBe(16)
		expect(ZoneLayout.links[2].width).toBe(16)
		expect(ZoneLayout.links[3].width).toBe(10)
	end)

	it("spawns players in the WestApron", function()
		expect(Zones.at(Content.zones(), ZoneLayout.SPAWN)).toBe("Spawn")
		local apron = ZoneLayout.zones[1]
		expect(ZoneLayout.SPAWN.X > apron.minX and ZoneLayout.SPAWN.X < apron.maxX).toBe(true)
	end)

	it("would fail if a tall stack blocked the spawn's view", function()
		local layout = ZoneLayout.blockout()
		table.insert(layout.obstacles, { name = "Test", minX = -30, maxX = -26, minZ = -2, maxZ = 2, height = 9 })
		expect(BlockoutCheck.validateBlockout(layout).reasons).toEqual({ "blocked-sightline" })
	end)
end)
