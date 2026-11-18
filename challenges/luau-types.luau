--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the types lesson (luau-types). Not part of the default suite.
-- Run during Play, server or client, or from the command bar:
--   require(game.ReplicatedStorage.GameTests.challenges["luau-types"]).run()
-- Checks parseItem and firstWhere in luau_types_work.luau. The type
-- annotations are checked separately, by luau-lsp analyze.

type Work = {
	parseItem: (value: unknown) -> string?,
	firstWhere: (list: { any }, predicate: (any) -> boolean) -> any,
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

local function run(ctx: ChallengeCtx?)
	local Work = require(script.Parent:WaitForChild("luau_types_work")) :: Work

	expect(ctx, "types_parse_speed", Work.parseItem("Speed") == "Speed", '"Speed" is a ShopItem')
	expect(ctx, "types_parse_shield", Work.parseItem("Shield") == "Shield", '"Shield" is a ShopItem')
	expect(ctx, "types_parse_pack", Work.parseItem("CoinPack") == "CoinPack", '"CoinPack" is a ShopItem')
	expect(ctx, "types_parse_case", Work.parseItem("speed") == nil, '"speed" (lower case) is not a ShopItem')
	expect(ctx, "types_parse_unknown", Work.parseItem("Nope") == nil, '"Nope" is not a ShopItem')
	expect(ctx, "types_parse_number", Work.parseItem(25) == nil, "a number is not a ShopItem")
	expect(ctx, "types_parse_nil", Work.parseItem(nil) == nil, "nil is not a ShopItem")
	expect(ctx, "types_parse_table", Work.parseItem({ "Speed" }) == nil, "a table is not a ShopItem")

	local prices = { 40, 25, 0 }
	expect(ctx, "types_first_number", Work.firstWhere(prices, function(price: number): boolean
		return price < 30
	end) == 25, "firstWhere({ 40, 25, 0 }, price < 30) should be 25, the first match")
	local speed = { name = "Speed", price = 25 }
	local items = { { name = "Shield", price = 40 }, speed }
	expect(ctx, "types_first_table", Work.firstWhere(items, function(item: { name: string, price: number }): boolean
		return item.name == "Speed"
	end) == speed, "firstWhere should return the matching item itself")
	expect(ctx, "types_first_none", Work.firstWhere({}, function(_value: any): boolean
		return true
	end) == nil, "an empty list has no match")
end

return {
	name = "luau-types",
	milestone = "m06-drone-wrench",
	run = run,
}
