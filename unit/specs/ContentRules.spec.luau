--!strict

-- The rules for items and enemies as data: the shipped files pass, and
-- each kind of broken row gives one error that names the row and the
-- field. Ported from the data-driven-content challenge checks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Content = require(ReplicatedStorage.Shared.Content)
local ContentRules = require(ReplicatedStorage.Shared.ContentRules)
local ShopLabels = require(ReplicatedStorage.Shared.ShopLabels)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local WRENCH = 34

local function strings(): { [string]: boolean }
	local keys: { [string]: boolean } = {}
	for key in ShopLabels.source() do
		keys[key] = true
	end
	return keys
end

local function yard(): ContentRules.Content
	local files = Content.files()
	return (
		{ items = table.clone(files.items), enemies = table.clone(files.enemies) } :: unknown
	) :: ContentRules.Content
end

-- Copies row `index` of a list, applies `change`, and returns the errors.
local function broken(list: "items" | "enemies", index: number, change: (row: { [string]: any }) -> ()): { string }
	local content = yard()
	local rows: { { [string]: any } } = if list == "items" then content.items else content.enemies
	local row = table.clone(rows[index])
	change(row)
	rows[index] = row
	return ContentRules.validate(content, strings(), WRENCH)
end

local function expectOne(errors: { string }, id: string, field: string)
	expect(errors).toHaveLength(1)
	expect(errors[1]).toContain(id)
	expect(errors[1]).toContain(field)
end

describe("ContentRules.validate", function()
	it("accepts the shipped items and enemies", function()
		expect(ContentRules.validate(yard(), strings(), WRENCH)).toEqual({})
	end)

	it("catches a negative or fractional price", function()
		expectOne(
			broken("items", 2, function(row)
				row.price = -5
			end),
			"Shield",
			"price"
		)
		expectOne(
			broken("items", 1, function(row)
				row.price = 24.5
			end),
			"Speed",
			"price"
		)
	end)

	it("catches a repeated or badly written id", function()
		expectOne(
			broken("items", 2, function(row)
				row.id = "Speed"
			end),
			"Speed",
			"id"
		)
		expectOne(
			broken("items", 2, function(row)
				row.id = "repair kit"
			end),
			"repair kit",
			"id"
		)
		expectOne(
			broken("enemies", 2, function(row)
				row.id = "Drone"
			end),
			"Drone",
			"id"
		)
	end)

	it("catches an unknown kind and a currency that does not fit the kind", function()
		expectOne(
			broken("items", 2, function(row)
				row.kind = "gadget"
			end),
			"Shield",
			"kind"
		)
		expectOne(
			broken("items", 1, function(row)
				row.currency = "Robux"
				row.price = nil
				row.productKey = "SPEED"
			end),
			"Speed",
			"currency"
		)
	end)

	it("keeps Robux prices out of the data and asks for a productKey", function()
		expectOne(
			broken("items", 5, function(row)
				row.price = 99
			end),
			"CoinPack",
			"price"
		)
		expectOne(
			broken("items", 6, function(row)
				row.productKey = nil
			end),
			"SpeedPass",
			"productKey"
		)
	end)

	it("needs a labelKey that is in the strings", function()
		expectOne(
			broken("items", 2, function(row)
				row.labelKey = "shop.sheild"
			end),
			"Shield",
			"labelKey"
		)
	end)

	it("catches broken enemy fields", function()
		expectOne(
			broken("enemies", 2, function(row)
				row.maxHealth = 0
			end),
			"Crawler",
			"maxHealth"
		)
		expectOne(
			broken("enemies", 1, function(row)
				row.maxHealth = 250
			end),
			"Drone",
			"maxHealth"
		)
		expectOne(
			broken("enemies", 1, function(row)
				row.damage = -1
			end),
			"Drone",
			"damage"
		)
		expectOne(
			broken("enemies", 2, function(row)
				row.speed = 0
			end),
			"Crawler",
			"speed"
		)
		expectOne(
			broken("enemies", 2, function(row)
				row.bounty = "8"
			end),
			"Crawler",
			"bounty"
		)
	end)

	it("reports every broken field, one error each", function()
		local content = yard()
		local first = table.clone(content.items[1])
		first.price = -1
		local second = table.clone(content.items[2])
		second.labelKey = "missing"
		local crawler = table.clone(content.enemies[2])
		crawler.speed = -3
		content.items[1] = first
		content.items[2] = second
		content.enemies[2] = crawler
		expect(ContentRules.validate(content, strings(), WRENCH)).toHaveLength(3)
	end)

	it("allows an enemy that takes exactly six hits", function()
		local errors = broken("enemies", 1, function(row)
			row.maxHealth = 204
		end)
		expect(errors).toEqual({})
	end)
end)

describe("ContentRules.hitsToKill", function()
	it("rounds up", function()
		expect(ContentRules.hitsToKill(68, 34)).toBe(2)
		expect(ContentRules.hitsToKill(100, 34)).toBe(3)
		expect(ContentRules.hitsToKill(204, 34)).toBe(6)
	end)
end)

describe("ContentRules.itemIdType", function()
	it("writes quoted, sorted ids whatever the order of the rows", function()
		local items = {
			{ id = "SpeedPass" },
			{ id = "Speed" },
			{ id = "CoinPack" },
			{ id = "Shield" },
		}
		expect(ContentRules.itemIdType(items)).toBe(
			'export type ItemId = "CoinPack" | "Shield" | "Speed" | "SpeedPass"'
		)
	end)
end)
