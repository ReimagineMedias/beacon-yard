--!strict

-- Starts from m14-ship.
-- Not part of the default suite. Capstone project 5: multi-product receipt router.

local ReceiptCatalog = require(script.Parent:WaitForChild("capstone_catalog_work")) :: {
	process: (
		balance: number,
		seen: { [string]: boolean },
		catalog: { [number]: { coins: number, sku: string } },
		purchaseId: string,
		productId: number,
		saveOk: boolean,
		recordOk: boolean
	) -> (number, string, string?),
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

return {
	name = "capstone-catalog",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		local catalog = {
			[101] = { coins = 50, sku = "SmallPack" },
			[202] = { coins = 150, sku = "BigPack" },
		}
		local seen: { [string]: boolean } = {}

		local b1, d1, s1 = ReceiptCatalog.process(10, seen, catalog, "p-1", 101, true, true)
		expect(
			ctx,
			"small_pack_grants",
			b1 == 60 and d1 == "PurchaseGranted" and s1 == "SmallPack",
			string.format("got %d %s %s", b1, d1, tostring(s1))
		)

		local b2, d2, s2 = ReceiptCatalog.process(b1, seen, catalog, "p-1", 101, true, true)
		expect(
			ctx,
			"replay_no_double_sku",
			b2 == 60 and d2 == "PurchaseGranted" and s2 == nil,
			string.format("replay got %d %s %s", b2, d2, tostring(s2))
		)

		local b3, d3, s3 = ReceiptCatalog.process(b2, seen, catalog, "p-2", 202, false, true)
		expect(
			ctx,
			"save_fail_rolls_back",
			b3 == 60 and d3 == "NotProcessedYet" and s3 == nil and seen["p-2"] == nil,
			string.format("save fail got %d %s seen=%s", b3, d3, tostring(seen["p-2"]))
		)

		local b4, d4, s4 = ReceiptCatalog.process(b3, seen, catalog, "p-2", 202, true, false)
		expect(
			ctx,
			"record_fail_rolls_back",
			b4 == 60 and d4 == "NotProcessedYet" and s4 == nil and seen["p-2"] == nil,
			string.format("record fail got %d %s seen=%s", b4, d4, tostring(seen["p-2"]))
		)

		local b5, d5, s5 = ReceiptCatalog.process(b4, seen, catalog, "p-2", 202, true, true)
		expect(
			ctx,
			"retry_after_failure_pays",
			b5 == 210 and d5 == "PurchaseGranted" and s5 == "BigPack",
			string.format("retry got %d %s %s", b5, d5, tostring(s5))
		)

		local b6, d6, s6 = ReceiptCatalog.process(b5, seen, catalog, "p-3", 0, true, true)
		local b7, d7, s7 = ReceiptCatalog.process(b6, seen, catalog, "p-4", 999, true, true)
		expect(
			ctx,
			"unknown_or_zero_rejected",
			b6 == 210 and d6 == "NotProcessedYet" and s6 == nil and b7 == 210 and d7 == "NotProcessedYet" and s7 == nil,
			string.format("bad product got %d/%s and %d/%s", b6, d6, b7, d7)
		)
	end,
}
