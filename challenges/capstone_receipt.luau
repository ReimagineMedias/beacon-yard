--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: receipt idempotency.
-- Run it with RunGameTests:Invoke("capstone_receipt") (see challenges/README.md).
-- The product is your COIN_PACK_PRODUCT_ID from Ids.luau, or a stand-in
-- number while that is 0. The logic under test only needs it to be set.
-- The purchase id lives in the profile record next to the coins, the way
-- MonetizationService saves it, so one save keeps both.

type Profile = {
	coins: number,
	recentPurchaseIds: { string },
}

local Receipt = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_receipt")) :: {
	apply: (
		profile: Profile,
		purchaseId: string,
		productId: number,
		expectedProduct: number,
		grant: number
	) -> boolean,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local Ids = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ids")) :: {
	COIN_PACK_PRODUCT_ID: number,
}

local PRODUCT = if Ids.COIN_PACK_PRODUCT_ID > 0 then Ids.COIN_PACK_PRODUCT_ID else 4242
local GRANT = 50
local LIMIT = 50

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

local function holds(profile: Profile, purchaseId: string): boolean
	return table.find(profile.recentPurchaseIds, purchaseId) ~= nil
end

return {
	name = "capstone-receipt",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local profile: Profile = { coins = 0, recentPurchaseIds = {} }
		local granted = Receipt.apply(profile, "purchase-1", PRODUCT, PRODUCT, GRANT)
		expect(
			ctx,
			"grant_once",
			profile.coins == 50 and granted == true,
			"first grant left " .. tostring(profile.coins)
		)
		expect(
			ctx,
			"id_saved_with_coins",
			holds(profile, "purchase-1") and #profile.recentPurchaseIds == 1,
			"the purchase id must be written into the profile record with the coins, got "
				.. tostring(#profile.recentPurchaseIds)
				.. " ids"
		)
		local againGranted = Receipt.apply(profile, "purchase-1", PRODUCT, PRODUCT, GRANT)
		expect(
			ctx,
			"replay_no_coins",
			profile.coins == 50 and againGranted == true and #profile.recentPurchaseIds == 1,
			"replay left " .. tostring(profile.coins) .. " granted " .. tostring(againGranted)
		)
		local otherGranted = Receipt.apply(profile, "purchase-2", PRODUCT, PRODUCT, GRANT)
		expect(
			ctx,
			"new_purchase",
			profile.coins == 100 and otherGranted == true,
			"a new purchase id pays again, got " .. tostring(profile.coins)
		)
		local wrongGranted = Receipt.apply(profile, "purchase-3", 0, PRODUCT, GRANT)
		expect(
			ctx,
			"product_zero",
			profile.coins == 100 and wrongGranted == false and not holds(profile, "purchase-3"),
			"product 0 must not grant or record, coins " .. tostring(profile.coins)
		)
		local strangerGranted = Receipt.apply(profile, "purchase-4", 111, PRODUCT, GRANT)
		expect(
			ctx,
			"wrong_product",
			profile.coins == 100 and strangerGranted == false and not holds(profile, "purchase-4"),
			"a different product id must not grant or record"
		)

		local busy: Profile = { coins = 0, recentPurchaseIds = {} }
		for index = 1, LIMIT + 10 do
			Receipt.apply(busy, "busy-" .. tostring(index), PRODUCT, PRODUCT, 1)
		end
		expect(
			ctx,
			"list_bounded",
			#busy.recentPurchaseIds == LIMIT
				and not holds(busy, "busy-10")
				and holds(busy, "busy-11")
				and holds(busy, "busy-" .. tostring(LIMIT + 10))
				and busy.coins == LIMIT + 10,
			"keep the last " .. tostring(LIMIT) .. " ids, got " .. tostring(#busy.recentPurchaseIds)
		)
	end,
}
