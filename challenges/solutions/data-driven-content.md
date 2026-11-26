# Data-driven content level 3: a validator for items and enemies

Starts from `m14-ship`.

The check is `challenges/data-driven-content.luau`. It is not part of the default suite. It passes Beacon Yard's shop and enemies as plain tables, so it needs no JSON file, no Lune and no change to `src/`. Edit `challenges/work/content_rules.luau`, not the test.

It feeds the real yard data (which must pass) and fifteen versions with one broken field each. Every broken row must give exactly one error that names the row's id and the field. Three broken fields at once must give three errors. It also checks the hits-to-kill design rule and the generated `ItemId` type line.

## Solution

`work/content_rules.luau`

```lua
local Rules = {}

local KINDS = { upgrade = "Coins", consumable = "Coins", pass = "Robux", pack = "Robux" }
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
			fail("items", i, item.id, "kind must be upgrade, consumable, pass or pack")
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
```

Each error starts with the list, the row number and the id, then names the field, so a designer reading CI output knows which row of which file to open. The validator collects every problem instead of stopping at the first, because a designer who fixes one line and waits for CI again for the next is a designer who stops trusting the pipeline.

The `KINDS` table ties each kind to its currency, so "a pass costs Robux" is data the rules read, not an `if` repeated in three places. Robux items carry a `productKey` instead of a price because the Creator Hub owns Robux prices; a second copy in the data would drift. `hitsToKill` turns a design rule into a check: with a wrench of 34 damage, an enemy over 204 health needs a seventh hit, and the validator refuses it before a playtest has to find out. The generated type uses `%q` so every id is quoted the way Luau expects, and sorts them so regenerating never reorders the file.

Passes: `yard_data_valid`, `item_negative_price`, `item_fractional_price`, `item_duplicate_id`, `item_bad_id`, `item_unknown_kind`, `item_wrong_currency`, `item_robux_price`, `item_missing_product`, `item_missing_label`, `enemy_zero_health`, `enemy_too_tough`, `enemy_negative_damage`, `enemy_zero_speed`, `enemy_text_bounty`, `enemy_duplicate_id`, `reports_every_error`, `hits_to_kill`, `six_hits_allowed`, `generated_item_type`.
