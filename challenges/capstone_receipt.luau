--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: receipt idempotency.
-- The product is your COIN_PACK_PRODUCT_ID from Ids.luau, or a stand-in
-- number while that is 0. The logic under test only needs it to be set.

local Receipt = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_receipt")) :: {
	apply: (
		balance: number,
		seen: { [string]: boolean },
		purchaseId: string,
		productId: number,
		expectedProduct: number,
		grant: number
	) -> (number, boolean),
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local Ids = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ids")) :: {
	COIN_PACK_PRODUCT_ID: number,
}

local PRODUCT = if Ids.COIN_PACK_PRODUCT_ID > 0 then Ids.COIN_PACK_PRODUCT_ID else 4242
local GRANT = 50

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

return {
	name = "capstone-receipt",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local seen: { [string]: boolean } = {}
		local balance, granted = Receipt.apply(0, seen, "purchase-1", PRODUCT, PRODUCT, GRANT)
		expect(ctx, "grant_once", balance == 50 and granted == true, "first grant left " .. tostring(balance))
		local again, againGranted = Receipt.apply(balance, seen, "purchase-1", PRODUCT, PRODUCT, GRANT)
		expect(
			ctx,
			"replay_no_coins",
			again == 50 and againGranted == true,
			"replay left " .. tostring(again) .. " granted " .. tostring(againGranted)
		)
		local other, otherGranted = Receipt.apply(again, seen, "purchase-2", PRODUCT, PRODUCT, GRANT)
		expect(
			ctx,
			"new_purchase",
			other == 100 and otherGranted == true,
			"a new purchase id pays again, got " .. tostring(other)
		)
		local wrong, wrongGranted = Receipt.apply(other, seen, "purchase-3", 0, PRODUCT, GRANT)
		expect(
			ctx,
			"product_zero",
			wrong == 100 and wrongGranted == false,
			"product 0 must not grant, balance " .. tostring(wrong)
		)
		local stranger, strangerGranted = Receipt.apply(wrong, seen, "purchase-4", 111, PRODUCT, GRANT)
		expect(
			ctx,
			"wrong_product",
			stranger == 100 and strangerGranted == false,
			"a different product id must not grant"
		)
	end,
}
