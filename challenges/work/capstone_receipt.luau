--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: Coin Pack receipts.
-- The profile record holds the coins and the last 50 purchase ids. A
-- grant adds the coins and writes the id into that same record, so one
-- save keeps both. The Coin Pack product grants 50 once. The same purchase
-- id does not grant again, and a replay still returns granted. A different
-- product id grants nothing and records nothing. Keep at most
-- LIMIT ids: when a new one pushes the list past that, drop the oldest.
-- Do not edit capstone_receipt.luau.

local Receipt = {}

export type Profile = {
	coins: number,
	recentPurchaseIds: { string },
}

local LIMIT = 50

function Receipt.apply(
	profile: Profile,
	purchaseId: string,
	productId: number,
	expectedProduct: number,
	grant: number
): boolean
	local _ = LIMIT
	table.insert(profile.recentPurchaseIds, purchaseId)
	profile.coins += grant
	return true
end

return Receipt
