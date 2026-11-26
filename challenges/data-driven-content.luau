--!strict

-- Starts from m14-ship.
-- Level 3 check for the Data-driven content lesson: the rules that check
-- Beacon Yard's items and enemies as data before they ship, and the
-- generated ItemId type. Plain tables only, so it needs no place, no
-- JSON file and no Lune.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("data-driven-content") (see challenges/README.md).
-- It reads only work/content_rules.luau.

type Content = {
	items: { { [string]: any } },
	enemies: { { [string]: any } },
}

local Rules = require(script.Parent:WaitForChild("work"):WaitForChild("content_rules")) :: {
	validate: (content: Content, strings: { [string]: boolean }, wrenchDamage: number) -> { string },
	itemIdType: (items: { { [string]: any } }) -> string,
	hitsToKill: (maxHealth: number, damage: number) -> number,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

-- The label keys that exist in src/locale/Strings.csv at m14-ship.
local STRINGS: { [string]: boolean } = {
	["shop.speed"] = true,
	["shop.shield"] = true,
	["shop.pack"] = true,
	["shop.pass"] = true,
}

-- WRENCH_DAMAGE in Config.luau.
local WRENCH = 34

-- Beacon Yard's shop and enemies at m14-ship, written as data.
local function yard(): Content
	return {
		items = {
			{ id = "Speed", kind = "upgrade", price = 25, currency = "Coins", labelKey = "shop.speed" },
			{ id = "Shield", kind = "consumable", price = 40, currency = "Coins", labelKey = "shop.shield" },
			{ id = "CoinPack", kind = "pack", currency = "Robux", productKey = "COIN_PACK", labelKey = "shop.pack" },
			{ id = "SpeedPass", kind = "pass", currency = "Robux", productKey = "SPEED_PASS", labelKey = "shop.pass" },
		},
		enemies = {
			{ id = "Drone", maxHealth = 100, damage = 15, speed = 12, bounty = 0 },
			{ id = "Crawler", maxHealth = 68, damage = 10, speed = 11, bounty = 8 },
		},
	}
end

local function errorsFor(change: (content: Content) -> ()): { string }
	local content = yard()
	change(content)
	return Rules.validate(content, STRINGS, WRENCH)
end

-- One error that names the row id and a word from the broken field.
local function oneError(errors: { string }, id: string, field: string): (boolean, string)
	local text = table.concat(errors, " | ")
	if #errors ~= 1 then
		return false, "expected 1 error, got " .. #errors .. ": " .. text
	end
	if string.find(errors[1], id, 1, true) == nil or string.find(errors[1], field, 1, true) == nil then
		return false, "the error must name " .. id .. " and " .. field .. ", got " .. text
	end
	return true, text
end

local function run(ctx: ChallengeCtx?)
	local clean = Rules.validate(yard(), STRINGS, WRENCH)
	expect(ctx, "yard_data_valid", #clean == 0, "the real yard data has no errors, got " .. table.concat(clean, " | "))

	local cases: { { name: string, id: string, field: string, change: (content: Content) -> () } } = {
		{
			name = "item_negative_price",
			id = "Shield",
			field = "price",
			change = function(c)
				c.items[2].price = -5
			end,
		},
		{
			name = "item_fractional_price",
			id = "Speed",
			field = "price",
			change = function(c)
				c.items[1].price = 24.5
			end,
		},
		{
			name = "item_duplicate_id",
			id = "Speed",
			field = "id",
			change = function(c)
				c.items[2].id = "Speed"
			end,
		},
		{
			name = "item_bad_id",
			id = "repair kit",
			field = "id",
			change = function(c)
				c.items[2].id = "repair kit"
			end,
		},
		{
			name = "item_unknown_kind",
			id = "Shield",
			field = "kind",
			change = function(c)
				c.items[2].kind = "gadget"
			end,
		},
		{
			name = "item_wrong_currency",
			id = "Speed",
			field = "currency",
			change = function(c)
				c.items[1].currency = "Robux"
				c.items[1].price = nil
				c.items[1].productKey = "SPEED"
			end,
		},
		{
			name = "item_robux_price",
			id = "CoinPack",
			field = "price",
			change = function(c)
				c.items[3].price = 99
			end,
		},
		{
			name = "item_missing_product",
			id = "SpeedPass",
			field = "productKey",
			change = function(c)
				c.items[4].productKey = nil
			end,
		},
		{
			name = "item_missing_label",
			id = "Shield",
			field = "labelKey",
			change = function(c)
				c.items[2].labelKey = "shop.sheild"
			end,
		},
		{
			name = "enemy_zero_health",
			id = "Crawler",
			field = "maxHealth",
			change = function(c)
				c.enemies[2].maxHealth = 0
			end,
		},
		{
			name = "enemy_too_tough",
			id = "Drone",
			field = "maxHealth",
			change = function(c)
				c.enemies[1].maxHealth = 250
			end,
		},
		{
			name = "enemy_negative_damage",
			id = "Drone",
			field = "damage",
			change = function(c)
				c.enemies[1].damage = -1
			end,
		},
		{
			name = "enemy_zero_speed",
			id = "Crawler",
			field = "speed",
			change = function(c)
				c.enemies[2].speed = 0
			end,
		},
		{
			name = "enemy_text_bounty",
			id = "Crawler",
			field = "bounty",
			change = function(c)
				c.enemies[2].bounty = "8"
			end,
		},
		{
			name = "enemy_duplicate_id",
			id = "Drone",
			field = "id",
			change = function(c)
				c.enemies[2].id = "Drone"
			end,
		},
	}
	for _, case in cases do
		local ok, why = oneError(errorsFor(case.change), case.id, case.field)
		expect(ctx, case.name, ok, why)
	end

	local many = errorsFor(function(c)
		c.items[1].price = -1
		c.items[2].labelKey = "missing"
		c.enemies[2].speed = -3
	end)
	expect(ctx, "reports_every_error", #many == 3, "three broken fields give three errors, got " .. #many)

	expect(
		ctx,
		"hits_to_kill",
		Rules.hitsToKill(68, 34) == 2 and Rules.hitsToKill(100, 34) == 3 and Rules.hitsToKill(204, 34) == 6,
		"68 HP takes 2 hits of 34, 100 takes 3, 204 takes 6"
	)
	expect(ctx, "six_hits_allowed", #errorsFor(function(c)
		c.enemies[1].maxHealth = 204
	end) == 0, "an enemy that takes exactly 6 hits is allowed")

	local shuffled = yard()
	shuffled.items[1], shuffled.items[4] = shuffled.items[4], shuffled.items[1]
	local generated = Rules.itemIdType(shuffled.items)
	expect(
		ctx,
		"generated_item_type",
		generated == 'export type ItemId = "CoinPack" | "Shield" | "Speed" | "SpeedPass"',
		"the generated type lists every id, sorted, got " .. generated
	)

	print("TEST SUITE DONE")
end

return {
	name = "data-driven-content",
	milestone = "m14-ship",
	run = run,
}
