--!strict

-- The import of the BeaconYard_v1 record from m07 and earlier. Old
-- records are data nobody controls, so every field is read defensively.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local DataMigration = require(ServerStorage.Server.DataMigration)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("DataMigration.apply", function()
	it("copies coins and the speed upgrade, rounding coins down", function()
		local data = DataMigration.template()
		local imported = DataMigration.apply(data, { coins = 120.7, speedOwned = true })
		expect(imported).toBe(true)
		expect(data.coins).toBe(120)
		expect(data.speedOwned).toBe(true)
		expect(data.legacyImported).toBe(true)
	end)

	it("imports only once", function()
		local data = DataMigration.template()
		DataMigration.apply(data, { coins = 10, speedOwned = false })
		expect(DataMigration.apply(data, { coins = 999, speedOwned = true })).toBe(false)
		expect(data.coins).toBe(10)
		expect(data.speedOwned).toBe(false)
	end)

	it("adds to coins already earned instead of replacing them", function()
		local data = DataMigration.template()
		data.coins = 15
		DataMigration.apply(data, { coins = 30, speedOwned = false })
		expect(data.coins).toBe(45)
	end)

	it("turns a broken record into zero coins", function()
		local data = DataMigration.template()
		expect(DataMigration.apply(data, { coins = -5, speedOwned = "yes" })).toBe(true)
		expect(data.coins).toBe(0)
		expect(data.speedOwned).toBe(false)
	end)

	it("marks a player with no old record as looked at", function()
		local data = DataMigration.template()
		expect(DataMigration.apply(data, nil)).toBe(false)
		expect(data.legacyImported).toBe(true)
	end)
end)
