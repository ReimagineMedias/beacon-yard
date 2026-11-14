--!strict

-- The words on the shop buttons, as plain functions from numbers to text.
-- Keeping them out of the UI means the same rule runs wherever the text
-- is drawn, and a test can check every sentence without building a
-- single Instance. The shop screen (ShopApp) only decides where the text
-- goes.

local ShopLabels = {}

function ShopLabels.price(price: number): string
	return string.format("%d coins", price)
end

-- A coin-priced item. Short of coins it says how many more it needs;
-- otherwise it says what the item does.
function ShopLabels.item(name: string, price: number, coins: number, detail: string): string
	local short = price - coins
	if short > 0 then
		return string.format("%s\n%s, need %d more", name, ShopLabels.price(price), short)
	end
	return string.format("%s\n%s, %s", name, ShopLabels.price(price), detail)
end

function ShopLabels.wallet(coins: number): string
	return string.format("You have %d coins", coins)
end

-- The Coin Pack is a developer product, so it says so until its id is set.
function ShopLabels.pack(ready: boolean, packCoins: number): string
	if ready then
		return string.format("Coin Pack\n%d coins", packCoins)
	end
	return "Coin Pack\nset COIN_PACK_PRODUCT_ID"
end

-- The Speed Pass is a game pass: owned for good, or bought with Robux.
function ShopLabels.pass(ready: boolean, owned: boolean, bonus: number): string
	if not ready then
		return "Speed Pass\nset SPEED_PASS_ID"
	end
	if owned then
		return "Speed Pass\nowned"
	end
	return string.format("Speed Pass\n+%d speed for good, Robux", bonus)
end

return ShopLabels
