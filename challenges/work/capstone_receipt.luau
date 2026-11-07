--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: Coin Pack receipts.
-- The Coin Pack product grants 50 once. The same purchase id does not grant again.
-- A replay still returns granted. A different product id grants nothing.
-- Do not edit capstone_receipt.luau.

local Receipt = {}

function Receipt.apply(
	balance: number,
	seen: { [string]: boolean },
	purchaseId: string,
	productId: number,
	expectedProduct: number,
	grant: number
): (number, boolean)
	seen[purchaseId] = true
	return balance + grant, true
end

return Receipt
