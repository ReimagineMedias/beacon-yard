--!strict

-- The content rules: the shipped JSON passes, and each kind of broken row
-- is caught with a line that says where and why.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ContentSchema = require(ReplicatedStorage.Shared.ContentSchema)
local Content = require(ReplicatedStorage.Shared.Content)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function rewards(rows: { unknown }): { string }
	return ContentSchema.validate("rewards", rows)
end

-- The rows the game reads by name, so a test file can leave one out.
local PICKUP = { id = "CoinPickup", coins = 5 }
local SURVIVAL = { id = "SurvivalBonus", coins = 10 }
local PACK = { id = "CoinPack", coins = 50 }
local REPAIR = { id = "BeaconRepair", coins = 15 }

describe("ContentSchema.validate", function()
	it("accepts the shipped content", function()
		local files = (Content.files() :: unknown) :: { [string]: unknown }
		expect(ContentSchema.validateAll(files)).toEqual({})
	end)

	it("catches a negative or fractional number", function()
		local bad = table.clone(SURVIVAL)
		bad.coins = -3.5
		local errors = rewards({ PICKUP, bad, PACK, REPAIR })
		expect(errors).toContain("rewards[2].coins: must be a whole number")
		expect(errors).toContain("rewards[2].coins: must be at least 0")
	end)

	it("catches a missing field and an unknown one", function()
		local errors = rewards({ PICKUP, { id = "SurvivalBonus", gems = 10 }, PACK, REPAIR })
		expect(errors).toContain("rewards[2].coins: missing")
		expect(errors).toContain("rewards[2]: unknown field gems")
	end)

	it("catches a value outside its list", function()
		local errors = ContentSchema.validate("quests", {
			{ id = "A", label = "A", kind = "yearly", event = "coin", target = 1, reward = 1 },
		})
		expect(errors[1]).toBe("quests[1].kind: must be one of daily, weekly")
	end)

	it("catches a duplicate id and a row the game needs", function()
		local errors = rewards({ PICKUP, PICKUP, PACK, REPAIR })
		expect(errors).toContain("rewards[2].id: CoinPickup is used twice")
		expect(errors).toContain("rewards: the game needs a row with id SurvivalBonus")
	end)

	it("checks vectors", function()
		local errors = ContentSchema.validate("zones", {
			{ id = "Yard", label = "Yard", center = { 0, 0 }, size = { 4, 0, 4 }, landmark = false },
		})
		expect(errors).toContain("zones[1].center: must be three numbers [x, y, z]")
		expect(errors).toContain("zones[1].size: every component must be above 0")
	end)

	it("reports a file with no schema", function()
		expect(ContentSchema.validateAll({ rewards = { PICKUP }, extra = {} })).toContain(
			"extra: no schema for this file"
		)
	end)

	it("leaves items and enemies to ContentRules", function()
		local errors = ContentSchema.validateAll((Content.files() :: unknown) :: { [string]: unknown })
		expect(errors).toEqual({})
	end)
end)

describe("ContentSchema.generateTypes", function()
	it("writes one row type per file", function()
		local text = ContentSchema.generateTypes('export type ItemId = "Speed"')
		expect(text).toContain('export type ItemId = "Speed"')
		expect(text).toContain("export type ItemRow = {")
		expect(text).toContain("items: { ItemRow },")
		expect(text).toContain('kind: "daily" | "weekly",')
		expect(text).toContain("center: { number },")
		expect(text).toContain("zones: { ZoneRow },")
	end)

	it("runs the cross-row rules: enough quests", function()
		local quests = ContentSchema.validate("quests", {
			{ id = "A", label = "A", kind = "daily", event = "coin", target = 1, reward = 1 },
		})
		expect(quests).toContain("quests: the board needs at least 3 daily quests")
		expect(quests).toContain("quests: the board needs at least 1 weekly quest")
	end)
end)
