--!strict

-- Starts from m06-drone-wrench. The React shop arrives at m09-react-shop.
-- Learner file. The shop's logic as pure functions, so it needs no React.
--   reduce(state, action) returns the next state and never edits the
--   table it was given. Actions:
--     { type = "open" }                       open, nothing pending
--     { type = "close" }                      closed, nothing pending
--     { type = "buy", item = "Speed" }        pending = item, message cleared
--     { type = "feedback", text = "..." }     pending cleared, message = text
--   Any other action returns the same state table.
--   label(name, price, pending, packReady) is a button's text:
--     the CoinPack with packReady false: "Coin Pack\nset COIN_PACK_PRODUCT_ID"
--     the item that is pending:          name .. "\nWaiting"
--     the CoinPack otherwise:            "Coin Pack\n<price> coins"
--     any other item:                    name .. "\n<price> coins"
-- Do not edit ui-react.luau.

export type State = {
	open: boolean,
	pending: string?,
	message: string?,
}

export type Action = {
	type: string,
	item: string?,
	text: string?,
}

local Shop = {}

function Shop.reduce(state: State, action: Action): State
	return state
end

function Shop.label(name: string, price: number, pending: string?, packReady: boolean): string
	return ""
end

return Shop
