--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the luau-types Level 3 challenge.
-- parseItem turns a value that arrived from a client (typed unknown)
-- into a ShopItem, or nil when it is anything else. firstWhere is a
-- generic helper: it works for a list of any type T. Keep the
-- annotations; luau-lsp analyze should report nothing for this file.
-- challenges/luau-types.luau checks the behaviour.

export type ShopItem = "Speed" | "Shield" | "CoinPack"

local Work = {}

function Work.parseItem(_value: unknown): ShopItem?
	return nil
end

function Work.firstWhere<T>(_list: { T }, _predicate: (T) -> boolean): T?
	return nil
end

return Work
