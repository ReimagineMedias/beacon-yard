--!strict

-- Starts from m14-ship.
-- Learner file. The rules that check Beacon Yard's items and enemies as
-- data before they ship. CI runs them through a Lune script, a Studio
-- plugin can run them too, and this test runs them in the Course Runner.
--   validate(content, strings, wrenchDamage): every problem as one string
--   "<list>[<index>] (<id>): <message>", where the message names the field
--   (id, kind, currency, price, productKey, labelKey, maxHealth, damage,
--   speed or bounty). Report every problem, not just the first. Rules:
--     items: id is letters only, starts with a capital, and is unique;
--       kind is upgrade, consumable, pass or pack; upgrade and consumable
--       cost Coins, pass and pack cost Robux (currency must match);
--       a Coins item has a whole-number price of 0 or more; a Robux item
--       has no price (the Creator Hub owns it) and a productKey string;
--       labelKey is a key in strings.
--     enemies: id like an item id, unique; maxHealth a whole number of 1
--       or more that dies in at most 6 hits of wrenchDamage; damage and
--       bounty whole numbers of 0 or more; speed a number above 0.
--   hitsToKill(maxHealth, damage): wrench hits needed, rounded up.
--   itemIdType(items): the generated Luau line, ids quoted and sorted:
--     export type ItemId = "CoinPack" | "Shield" | "Speed" | "SpeedPass"
-- Do not edit data-driven-content.luau.

export type Item = { [string]: any }
export type Enemy = { [string]: any }

export type Content = {
	items: { Item },
	enemies: { Enemy },
}

local Rules = {}

function Rules.hitsToKill(maxHealth: number, damage: number): number
	return maxHealth // damage
end

function Rules.validate(_content: Content, _strings: { [string]: boolean }, _wrenchDamage: number): { string }
	return {}
end

function Rules.itemIdType(_items: { Item }): string
	return "export type ItemId = string"
end

return Rules
