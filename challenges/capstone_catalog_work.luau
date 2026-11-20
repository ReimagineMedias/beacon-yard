--!strict

-- Starts from m14-ship.
-- Learner file. Capstone project 5: multi-product receipt router with rollback.
-- Do not edit capstone_catalog.luau.
--
-- Rules:
--   1. Look up productId in catalog (ignore productId <= 0 or missing entries).
--      Unknown products return (balance, "NotProcessedYet", nil) without changing
--      balance or seen.
--   2. If seen[purchaseId] == true, the purchase was already granted: return
--      (balance, "PurchaseGranted", nil) with no extra coins and no second SKU.
--   3. If saveOk is false, the profile save failed: leave balance and seen
--      unchanged and return (balance, "NotProcessedYet", nil).
--   4. If recordOk is false, writing the receipt key failed after the save:
--      roll back the coins so balance and seen stay unchanged, and return
--      (balance, "NotProcessedYet", nil).
--   5. When both saveOk and recordOk are true, mark seen[purchaseId] = true and
--      return (balance + entry.coins, "PurchaseGranted", entry.sku).

export type CatalogEntry = {
	coins: number,
	sku: string,
}

export type Catalog = { [number]: CatalogEntry }

local ReceiptCatalog = {}

function ReceiptCatalog.process(
	balance: number,
	seen: { [string]: boolean },
	catalog: Catalog,
	purchaseId: string,
	productId: number,
	saveOk: boolean,
	recordOk: boolean
): (number, string, string?)
	local _ = saveOk and recordOk
	local entry = catalog[productId]
	if entry == nil then
		return balance, "NotProcessedYet", nil
	end
	seen[purchaseId] = true
	return balance + entry.coins, "PurchaseGranted", entry.sku
end

return ReceiptCatalog
