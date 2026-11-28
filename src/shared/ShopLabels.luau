--!strict

-- The words on the shop buttons, as plain functions from numbers to text.
-- Keeping them out of the UI means the same rule runs wherever the text
-- is drawn, and a test can check every sentence without building a
-- single Instance. The shop screen (ShopApp) only decides where the text
-- goes.
--
-- Every sentence is a template with a key. SOURCE holds the English
-- templates, and src/locale/Strings.csv holds the same keys with a French
-- and a Spanish column. Each function takes an optional translate
-- function. Without one the English template is used; the client passes
-- Localize.t, which asks the player's Translator and falls back to
-- English. A test checks that SOURCE and the CSV never drift apart.
-- Placeholders are written {name}, the same syntax the Translator fills.

export type Args = { [string]: string | number }

export type Translate = (key: string, args: Args?) -> string

local SOURCE: { [string]: string } = {
	["shop.title"] = "Quartermaster",
	["shop.close"] = "Close",
	["shop.speed"] = "Speed",
	["shop.speed.detail"] = "faster for good",
	["shop.shield"] = "Shield",
	["shop.shield.detail"] = "blocks one drone hit",
	["shop.price"] = "{n} coins",
	["shop.item.short"] = "{price}, need {short} more",
	["shop.item.ok"] = "{price}, {detail}",
	["shop.wallet"] = "You have {n} coins",
	["shop.pack"] = "Coin Pack",
	["shop.pack.ready"] = "{n} coins, {price}",
	["shop.pass"] = "Speed Pass",
	["shop.pass.owned"] = "owned",
	["shop.pass.sale"] = "+{bonus} speed for good, {price}",
	["shop.robux"] = "{n} Robux",
	["shop.robux.unknown"] = "Robux",
	["shop.repair"] = "Wrench repair",
	["shop.rebuild"] = "Rebuild the yard",
}

local ShopLabels = {}

-- A table of arguments with its type spelled out. A bare { n = 5 } is not
-- accepted where Args? is expected, because the type checker reads it as
-- a record with one number field, not as a table of strings to values.
local function withArgs(values: Args): Args
	return values
end

-- Fills each {name} in a template from args. A name with no value is
-- left as it is, so a missing argument shows up on screen instead of
-- turning into an empty string.
local function fill(template: string, args: Args?): string
	local filled = string.gsub(template, "{(%w+)}", function(name: string): string
		local value = if args then args[name] else nil
		if value == nil then
			return "{" .. name .. "}"
		end
		return tostring(value)
	end)
	return filled
end

-- The English text for a key. A key that is not in SOURCE comes back as
-- itself, which is also how a typo shows up.
function ShopLabels.english(key: string, args: Args?): string
	local template = SOURCE[key]
	if template == nil then
		return key
	end
	return fill(template, args)
end

-- A copy of the English templates, for the test that compares them to the
-- CSV.
function ShopLabels.source(): { [string]: string }
	return table.clone(SOURCE)
end

function ShopLabels.price(price: number, t: Translate?): string
	local translate: Translate = t or ShopLabels.english
	return translate("shop.price", withArgs({ n = price }))
end

-- A coin-priced item. Short of coins it says how many more it needs;
-- otherwise it says what the item does. The name and the detail arrive
-- already translated, because the caller knows which item it is.
function ShopLabels.item(name: string, price: number, coins: number, detail: string, t: Translate?): string
	local translate: Translate = t or ShopLabels.english
	local short = price - coins
	if short > 0 then
		return name
			.. "\n"
			.. translate("shop.item.short", withArgs({ price = ShopLabels.price(price, t), short = short }))
	end
	return name .. "\n" .. translate("shop.item.ok", withArgs({ price = ShopLabels.price(price, t), detail = detail }))
end

function ShopLabels.wallet(coins: number, t: Translate?): string
	local translate: Translate = t or ShopLabels.english
	return translate("shop.wallet", withArgs({ n = coins }))
end

-- The price in Robux, read live by the shop, or just the word Robux when
-- the lookup failed or has not arrived yet.
function ShopLabels.robux(robux: number?, t: Translate?): string
	local translate: Translate = t or ShopLabels.english
	if robux == nil then
		return translate("shop.robux.unknown")
	end
	return translate("shop.robux", withArgs({ n = robux }))
end

-- The Coin Pack is a developer product, so it says so until its id is set.
-- That line is for the developer, so it stays in English.
function ShopLabels.pack(ready: boolean, packCoins: number, t: Translate?, robux: number?): string
	local translate: Translate = t or ShopLabels.english
	if ready then
		local price = ShopLabels.robux(robux, t)
		return translate("shop.pack")
			.. "\n"
			.. translate("shop.pack.ready", withArgs({ n = packCoins, price = price }))
	end
	return translate("shop.pack") .. "\nset COIN_PACK_PRODUCT_ID"
end

-- The Speed Pass is a game pass: owned for good, or bought with Robux.
function ShopLabels.pass(ready: boolean, owned: boolean, bonus: number, t: Translate?, robux: number?): string
	local translate: Translate = t or ShopLabels.english
	local name = translate("shop.pass")
	if not ready then
		return name .. "\nset SPEED_PASS_ID"
	end
	if owned then
		return name .. "\n" .. translate("shop.pass.owned")
	end
	return name .. "\n" .. translate("shop.pass.sale", withArgs({ bonus = bonus, price = ShopLabels.robux(robux, t) }))
end

return ShopLabels
