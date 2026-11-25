--!strict

-- The rules of a developer product receipt, as plain functions with no
-- Roblox services in them. MonetizationService reads the receipt from
-- Roblox, finds the player's profile and saves it; this module only
-- changes a profile table in memory.
--
-- Roblox delivers a receipt again until a handler returns
-- PurchaseGranted, and may deliver it again after a server stopped
-- mid-handler. The safe order keeps the purchase id in the same saved
-- record as the coins: one save then holds both facts or neither. The
-- profile keeps the last RECENT_LIMIT ids, so the list stays small.
-- Roblox stops redelivering a receipt once it is granted, so a bounded
-- list is enough.

export type ReceiptInfo = {
	PurchaseId: string,
	PlayerId: number,
	ProductId: number,
}

-- The fields of a profile this module reads and writes.
export type ReceiptData = {
	coins: number,
	recentPurchaseIds: { string },
}

-- What applyReceipt changed, so undoReceipt can put it back exactly.
export type Applied = {
	-- The oldest id pushed out to keep the list at RECENT_LIMIT.
	evicted: string?,
}

local ReceiptRules = {}

ReceiptRules.RECENT_LIMIT = 50

function ReceiptRules.hasPurchase(data: ReceiptData, purchaseId: string): boolean
	return table.find(data.recentPurchaseIds, purchaseId) ~= nil
end

-- Adds `grant` coins and records the purchase id in one step. Returns nil
-- without touching anything when the id is already recorded: a repeat
-- delivery grants nothing.
function ReceiptRules.applyReceipt(data: ReceiptData, receipt: ReceiptInfo, grant: number): Applied?
	if ReceiptRules.hasPurchase(data, receipt.PurchaseId) then
		return nil
	end
	data.coins += grant
	table.insert(data.recentPurchaseIds, receipt.PurchaseId)
	local evicted: string? = nil
	if #data.recentPurchaseIds > ReceiptRules.RECENT_LIMIT then
		evicted = table.remove(data.recentPurchaseIds, 1)
	end
	return { evicted = evicted }
end

-- Takes back a grant whose save failed, so a retry starts clean. Coins
-- are subtracted rather than restored, because the player may have spent
-- some while the save was waiting.
function ReceiptRules.undoReceipt(data: ReceiptData, receipt: ReceiptInfo, grant: number, applied: Applied)
	local index = table.find(data.recentPurchaseIds, receipt.PurchaseId)
	if index == nil then
		return
	end
	table.remove(data.recentPurchaseIds, index)
	if applied.evicted ~= nil then
		table.insert(data.recentPurchaseIds, 1, applied.evicted)
	end
	data.coins -= grant
end

return ReceiptRules
