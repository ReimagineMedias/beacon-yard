--!strict

-- The exchange ledger (Track C). Players list an item for coins, another
-- player buys it, and the seller is paid. The listing lives in a DataStore
-- that every server shares, so two servers can reach for the same listing at
-- the same moment, a request can fail halfway, and a client can send the
-- same receipt twice. Nothing may be duplicated or lost: not an item, not a
-- coin.
--
-- This file is the stub. You write the real ledger in
-- challenges/work/exchange_ledger.luau, pass the red team
-- (RunGameTests:Invoke("track-c-redteam", "track-c-redteam")), and paste the
-- finished file here. ExchangeService starts the exchange when STUB is gone.
-- Keep the exported types and the two limits: ExchangeService and RemoteGuard
-- read them.
--
-- ExchangeLedger.new(store, mailbox, options?) and its three methods, called
-- with a colon (ledger:list(...)):
--
--   store     a DataStore-like object with :GetAsync(key) and
--             :UpdateAsync(key, transform). transform gets the current value
--             (nil if there is none) and returns the new value, or nil to
--             write nothing. It may run more than once, so it must be safe to
--             repeat and must not change anything outside itself. A call can
--             throw, before or after the write committed. Values must be
--             plain data: strings, finite numbers, booleans and tables with
--             string keys.
--   mailbox   a second store for the sellers' credits. The key is the
--             seller's UserId as a string. The value maps listing id to the
--             coins owed: { ["12"] = 250 }. DataService applies each entry
--             once when the seller's profile loads (ExchangeMail), then
--             removes it.
--   options   optional:
--               canTrade(userId) -> boolean   policy check; false means this
--                                             player may not trade (default true)
--               nudge(sellerId)               called after a credit is written
--                                             (ExchangeService tells the seller's
--                                             server through MessagingService)
--               sleep(seconds)                wait between retries (default task.wait)
--
-- ledger:list(sellerId, item, qty, price) -> (ok, listingId | reason)
--     The caller has already taken the items out of the seller's inventory.
--     qty is a whole number from 1 to MAX_QTY, price a whole number from 1 to
--     MAX_PRICE, both inclusive. The listing id is a string.
-- ledger:claim(listingId, buyerId, purchaseId, offer?) -> (ok, reason)
--     Gives the listing to one buyer. ok means this buyer now owns it and will
--     pay `price`. Calling again with the same buyer and purchaseId is ok too
--     (it changes nothing). offer is { item, qty, price } as the buyer saw it;
--     when it is given and the listing differs, refuse.
-- ledger:settle(listingId) -> (ok, reason)
--     Credits the seller once for a claimed listing. Calling it again is ok.
--
-- Never throw: return false and a short reason. The reason "unavailable"
-- means the store could not be reached: ExchangeService keeps the purchase
-- and tries again, so use it for nothing else.

local ExchangeLedger = {}

-- True in this stub only. A finished ledger does not define it.
ExchangeLedger.STUB = true

ExchangeLedger.MAX_QTY = 999
ExchangeLedger.MAX_PRICE = 1000000

export type Store = {
	GetAsync: (self: Store, key: string) -> unknown,
	UpdateAsync: (self: Store, key: string, transform: (old: unknown) -> unknown) -> unknown,
}

export type Offer = { item: string, qty: number, price: number }

export type Options = {
	canTrade: ((userId: number) -> boolean)?,
	nudge: ((sellerId: number) -> ())?,
	sleep: ((seconds: number) -> ())?,
}

export type Ledger = {
	list: (self: Ledger, sellerId: number, item: string, qty: number, price: number) -> (boolean, string),
	claim: (self: Ledger, listingId: string, buyerId: number, purchaseId: string, offer: Offer?) -> (boolean, string),
	settle: (self: Ledger, listingId: string) -> (boolean, string),
}

function ExchangeLedger.new(_store: Store, _mailbox: Store, _options: Options?): Ledger
	local ledger = {} :: Ledger

	function ledger.list(_self: Ledger, _sellerId: number, _item: string, _qty: number, _price: number)
		return false, "not implemented"
	end

	function ledger.claim(_self: Ledger, _listingId: string, _buyerId: number, _purchaseId: string, _offer: Offer?)
		return false, "not implemented"
	end

	function ledger.settle(_self: Ledger, _listingId: string)
		return false, "not implemented"
	end

	return ledger
end

return ExchangeLedger
