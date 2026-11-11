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

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: unknown)
	local ShopLabels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShopLabels")) :: {
		price: (price: number) -> string,
		item: (name: string, price: number, coins: number, detail: string) -> string,
	}
	local one = ShopLabels.price(1)
	local zero = ShopLabels.price(0)
	local many = ShopLabels.price(25)
	local sentence = ShopLabels.item("Trinket", 1, 5, "shiny")
	if one ~= "1 coin" then
		fail(NAME, "price(1) was '" .. one .. "', wanted '1 coin'")
	elseif zero ~= "0 coins" or many ~= "25 coins" then
		fail(NAME, "price(0) was '" .. zero .. "' and price(25) was '" .. many .. "'")
	elseif sentence ~= "Trinket\n1 coin, shiny" then
		fail(NAME, "item() did not use price(): '" .. sentence .. "'")
	else
		pass(NAME)
	end
end

return {
	name = "react-pluralize",
	milestone = "m09-react-shop",
	run = run,
}
