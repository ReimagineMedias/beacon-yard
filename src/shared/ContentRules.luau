--!strict

-- The finished rules from the data-driven-content lesson, now used by the
-- game. They check Beacon Yard's items and enemies (data/items.json and
-- data/enemies.json) before they ship. CI runs them through
-- scripts/check-data.luau, Config runs them when the game boots, and a
-- Studio plugin can run them too. This module is pure: no Roblox calls.
--   validate(content, strings, wrenchDamage): every problem as one string
--   "<list>[<index>] (<id>): <message>", where the message names the field
--   (id, kind, currency, price, productKey, labelKey, maxHealth, damage,
--   speed or bounty). Every problem is reported, not just the first.
--     items: id is letters only, starts with a capital, and is unique;
--       kind is upgrade, consumable, upkeep, rebuild, pass or pack;
--       upgrade, consumable, upkeep and rebuild cost Coins, pass and pack
--       cost Robux (currency must match); a Coins item has a whole-number
--       price of 0 or more (a rebuild costs 0, it resets progress instead);
--       a Robux item has no price (the Creator Hub owns it) and a
--       productKey string; labelKey is a key in strings.
--     enemies: id like an item id, unique; maxHealth a whole number of 1
--       or more that dies in at most 6 hits of wrenchDamage; damage and
--       bounty whole numbers of 0 or more; speed a number above 0.
--   hitsToKill(maxHealth, damage): wrench hits needed, rounded up.
--   itemIdType(items): the generated Luau line, ids quoted and sorted:
--     export type ItemId = "CoinPack" | "Shield" | "Speed" | "SpeedPass"

export type Item = { [string]: any }
export type Enemy = { [string]: any }

export type Content = {
	items: { Item },
	enemies: { Enemy },
}

local Rules = {}

-- Each kind with the currency it is paid in. upkeep (the wrench repair)
-- and rebuild are kinds the lesson's four did not have.
local KINDS =
	{ upgrade = "Coins", consumable = "Coins", upkeep = "Coins", rebuild = "Coins", pass = "Robux", pack = "Robux" }
local MAX_HITS = 6

local function isWhole(value: any, min: number): boolean
	return type(value) == "number" and value == math.floor(value) and value >= min
end

local function isId(value: any): boolean
	return type(value) == "string" and string.match(value, "^%u%a*$") ~= nil
end

function Rules.hitsToKill(maxHealth: number, damage: number): number
	return math.ceil(maxHealth / damage)
end

function Rules.validate(content: Content, strings: { [string]: boolean }, wrenchDamage: number): { string }
	local errors = {}
	local function fail(list: string, index: number, id: any, message: string)
		table.insert(errors, string.format("%s[%d] (%s): %s", list, index, tostring(id), message))
	end

	local seenItems: { [string]: boolean } = {}
	for i, item in content.items do
		if not isId(item.id) then
			fail("items", i, item.id, "id must be letters only and start with a capital")
		elseif seenItems[item.id] then
			fail("items", i, item.id, "id is used twice")
		else
			seenItems[item.id] = true
		end
		local currency = KINDS[item.kind]
		if currency == nil then
			fail("items", i, item.id, "kind must be upgrade, consumable, upkeep, rebuild, pass or pack")
		elseif item.currency ~= currency then
			fail("items", i, item.id, string.format("currency must be %s for a %s", currency, item.kind))
		end
		if item.currency == "Coins" and not isWhole(item.price, 0) then
			fail("items", i, item.id, "price must be a whole number of 0 or more")
		end
		if item.currency == "Robux" then
			if item.price ~= nil then
				fail("items", i, item.id, "price must be left out: the Creator Hub owns Robux prices")
			end
			if type(item.productKey) ~= "string" or item.productKey == "" then
				fail("items", i, item.id, "productKey must name the id key in Ids.luau")
			end
		end
		if type(item.labelKey) ~= "string" or not strings[item.labelKey] then
			fail("items", i, item.id, "labelKey must be a key in Strings.csv")
		end
	end

	local seenEnemies: { [string]: boolean } = {}
	for i, enemy in content.enemies do
		if not isId(enemy.id) then
			fail("enemies", i, enemy.id, "id must be letters only and start with a capital")
		elseif seenEnemies[enemy.id] then
			fail("enemies", i, enemy.id, "id is used twice")
		else
			seenEnemies[enemy.id] = true
		end
		if not isWhole(enemy.maxHealth, 1) then
			fail("enemies", i, enemy.id, "maxHealth must be a whole number of 1 or more")
		elseif Rules.hitsToKill(enemy.maxHealth, wrenchDamage) > MAX_HITS then
			fail(
				"enemies",
				i,
				enemy.id,
				string.format("maxHealth needs more than %d wrench hits of %d", MAX_HITS, wrenchDamage)
			)
		end
		if not isWhole(enemy.damage, 0) then
			fail("enemies", i, enemy.id, "damage must be a whole number of 0 or more")
		end
		if type(enemy.speed) ~= "number" or enemy.speed <= 0 then
			fail("enemies", i, enemy.id, "speed must be a number above 0")
		end
		if not isWhole(enemy.bounty, 0) then
			fail("enemies", i, enemy.id, "bounty must be a whole number of 0 or more")
		end
	end
	return errors
end

function Rules.itemIdType(items: { Item }): string
	local ids = {}
	for _, item in items do
		table.insert(ids, string.format("%q", tostring(item.id)))
	end
	table.sort(ids)
	return "export type ItemId = " .. table.concat(ids, " | ")
end

return Rules
