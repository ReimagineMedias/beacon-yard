--!strict

-- Starts from m09-react-shop.
-- Level 2 for the React chapter: text is a function, not a component.
-- ShopLabels is plain Luau, so run this from either command bar:
--   require(game.ReplicatedStorage.GameTests.challenges["react-pluralize"]).run(nil)
-- ShopLabels.price must say "1 coin" for one coin and "N coins" for any
-- other number, and the item sentences must use it. Not part of the
-- default suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAME = "react_pluralize"

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local ShopLabels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShopLabels")) :: {
		price: (price: number) -> string,
		item: (name: string, price: number, coins: number, detail: string) -> string,
	}
	local one = ShopLabels.price(1)
	local zero = ShopLabels.price(0)
	local many = ShopLabels.price(25)
	local sentence = ShopLabels.item("Trinket", 1, 5, "shiny")
	if one ~= "1 coin" then
		expect(NAME, false, "price(1) was '" .. one .. "', wanted '1 coin'")
	elseif zero ~= "0 coins" or many ~= "25 coins" then
		expect(NAME, false, "price(0) was '" .. zero .. "' and price(25) was '" .. many .. "'")
	elseif sentence ~= "Trinket\n1 coin, shiny" then
		expect(NAME, false, "item() did not use price(): '" .. sentence .. "'")
	else
		expect(NAME, true, "")
	end
end

return {
	name = "react-pluralize",
	milestone = "m09-react-shop",
	run = run,
}
