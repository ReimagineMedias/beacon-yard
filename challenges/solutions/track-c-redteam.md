# Track C, the exchange: a ledger that survives the red team

Starts from the `track/c-exchange` branch (it is pure, so it also runs from `m14-ship`). Show this after you have tried. Edit only `challenges/work/exchange_ledger.luau`. The check is `challenges/track-c-redteam.luau`; run it in Play from the server command bar, or with Lune:

```lua
game.ServerScriptService.RunGameTests:Invoke("track-c-redteam", "track-c-redteam")
```

```sh
lune run scripts/lune/run-challenge track-c-redteam exchange_ledger
```

When it passes, paste the file into `src/shared/ExchangeLedger.luau` on the branch. `ExchangeService` then starts by itself (see `TRACK_C.md`).

The stock file refuses everything, so the first thing the red team says is that a valid listing was refused.

## The idea

Three servers may touch one listing, and any store call can fail halfway. So no step may depend on a call having happened exactly once.

- Every record is keyed by something the caller already owns: a listing id, a purchaseId, a seller's UserId.
- Every write is a transform that gives the same answer when it runs twice and does nothing when the work is already done. The transform reads the latest value, never a value you read earlier, and changes nothing outside itself (it may run more than once; the red team runs it twice on purpose).
- Every call retries after a throw. The write may have committed before the error, so the repeat finds its own record and carries on.
- The money moves in three separate writes, each safe to repeat: the listing goes `open` to `claimed` (recording the buyer, the purchaseId and the price owed), the seller's credit goes into the mailbox keyed by listing id, and the listing goes `claimed` to `settled`. A crash between two of them is finished by `settle` on the next sweep.

## What each vector catches

| Vector | What a naive ledger does | What stops it |
|---|---|---|
| Disconnect mid-commit | Gives up after one error, or adds a credit again on the retry | Retry with the same id; the credit is `mail[listingId] = owed`, not `+=` |
| Cross-server steal | Reads the listing, then writes it back; two servers both win | The claim is one `UpdateAsync` that reads the latest value; the second server sees `claimed` and answers `taken` |
| Double confirm | Settles twice and pays twice | `settle` is idempotent by listing id and ends in `settled` |
| Negative or NaN | Accepts price `-50` or `0/0` | `isCount`: a whole number from 1 up to the limit, which also rejects infinity, strings and booleans |
| Offer swap | Charges the buyer what the listing says now | `claim` takes the offer the buyer saw and answers `changed` when the listing differs |
| Receipt replay | One receipt pays for two listings, or for another buyer | `receipt/<purchaseId>` is bound to one listing; the listing keeps the buyer and the purchaseId |
| Overflow | Accepts a quantity of 1e300 | `MAX_QTY` and `MAX_PRICE` are exact, inclusive limits |
| Restricted region | Trusts the caller | `options.canTrade` is asked for the seller in `list` and for the buyer in `claim` |

`list` is the one call a caller cannot safely repeat (a second call is a second listing), so it must survive a failed store call by itself. That is why it mints the id first and writes the listing second, both with retries, and why the red team calls a refusal after one failed store call a failure.

## Finished ledger

Two additions to the interface in the brief, both optional and both used by `ExchangeService`: the third argument of `new` (`canTrade`, `nudge`, `sleep`) and the fourth of `claim` (the offer the buyer saw).

```lua
--!strict

-- The exchange ledger. Listings live in one shared store, credits for sellers
-- in a mailbox store. Every write is safe to repeat: a listing id is minted
-- once, a claim is recorded by purchaseId, a credit is keyed by listing id.
-- That is what lets each call retry after a store error without
-- duplicating or losing anything.
--
-- Keys in `store`: "seq" (the id counter), "listing/<id>" (the listing),
-- "receipt/<purchaseId>" (which listing a receipt bought). Key in
-- `mailbox`: the seller's UserId, holding { [listingId] = coins }.

local ExchangeLedger = {}

ExchangeLedger.MAX_QTY = 999
ExchangeLedger.MAX_PRICE = 1000000

local ATTEMPTS = 5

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

type Listing = {
	id: string,
	seller: number,
	item: string,
	qty: number,
	price: number,
	state: string,
	buyer: number?,
	purchaseId: string?,
	owed: number?,
}

local function isCount(value: unknown, max: number): boolean
	return type(value) == "number" and value == value and value >= 1 and value <= max and value % 1 == 0
end

-- A UserId is a whole number that is not 0. Studio's test players have
-- negative ones, so the sign is not checked.
local function isUserId(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= 0 and value % 1 == 0 and math.abs(value) <= 2 ^ 52
end

local function isText(value: unknown): boolean
	return type(value) == "string" and #(value :: string) > 0 and #(value :: string) <= 100
end

function ExchangeLedger.new(store: Store, mailbox: Store, options: Options?): Ledger
	local rules: Options = options or {}
	local sleep = rules.sleep or task.wait

	-- Runs one store call again after a throw. The call may have committed
	-- before it threw, so everything inside must be safe to repeat.
	local function retry(fn: () -> ()): boolean
		for attempt = 1, ATTEMPTS do
			if pcall(fn) then
				return true
			end
			sleep(0.2 * attempt)
		end
		return false
	end

	local function allowed(userId: number): boolean
		local check = rules.canTrade
		if check == nil then
			return true
		end
		local ok, answer = pcall(check, userId)
		return ok and answer == true
	end

	local ledger = {} :: Ledger

	function ledger.list(_self: Ledger, sellerId: number, item: string, qty: number, price: number)
		if not isUserId(sellerId) or not isText(item) then
			return false, "invalid"
		end
		if not isCount(qty, ExchangeLedger.MAX_QTY) or not isCount(price, ExchangeLedger.MAX_PRICE) then
			return false, "invalid"
		end
		if not allowed(sellerId) then
			return false, "restricted"
		end
		-- Mint the id once. A repeat after a lost answer only skips a number.
		local minted = 0
		if
			not retry(function()
				store:UpdateAsync("seq", function(old: unknown): unknown
					minted = (if type(old) == "number" then old else 0) + 1
					return minted
				end)
			end)
		then
			return false, "unavailable"
		end
		local id = tostring(minted)
		local written = retry(function()
			store:UpdateAsync("listing/" .. id, function(old: unknown): unknown
				if old ~= nil then
					return nil
				end
				local listing: Listing = {
					id = id,
					seller = sellerId,
					item = item,
					qty = qty,
					price = price,
					state = "open",
				}
				return listing
			end)
		end)
		if not written then
			return false, "unavailable"
		end
		return true, id
	end

	function ledger.claim(_self: Ledger, listingId: string, buyerId: number, purchaseId: string, offer: Offer?)
		if not isText(listingId) or not isUserId(buyerId) or not isText(purchaseId) then
			return false, "invalid"
		end
		if not allowed(buyerId) then
			return false, "restricted"
		end
		-- One receipt buys one listing. Binding it twice to the same listing is fine.
		local boundTo: unknown = nil
		if
			not retry(function()
				store:UpdateAsync("receipt/" .. purchaseId, function(old: unknown): unknown
					if old == nil then
						boundTo = listingId
						return listingId
					end
					boundTo = old
					return nil
				end)
			end)
		then
			return false, "unavailable"
		end
		if boundTo ~= listingId then
			return false, "replayed"
		end
		-- Open to claimed, once. The transform reads the latest value, so a
		-- claim from another server shows up here as "taken".
		local verdict = "unavailable"
		if
			not retry(function()
				store:UpdateAsync("listing/" .. listingId, function(old: unknown): unknown
					verdict = "missing"
					if old == nil then
						return nil
					end
					local listing = old :: Listing
					if listing.state == "open" then
						if
							offer ~= nil
							and (listing.item ~= offer.item or listing.qty ~= offer.qty or listing.price ~= offer.price)
						then
							verdict = "changed"
							return nil
						end
						listing.state = "claimed"
						listing.buyer = buyerId
						listing.purchaseId = purchaseId
						listing.owed = listing.price
						verdict = "claimed"
						return listing
					end
					if listing.buyer == buyerId and listing.purchaseId == purchaseId then
						verdict = "already"
					else
						verdict = "taken"
					end
					return nil
				end)
			end)
		then
			return false, "unavailable"
		end
		return verdict == "claimed" or verdict == "already", verdict
	end

	function ledger.settle(_self: Ledger, listingId: string)
		if not isText(listingId) then
			return false, "invalid"
		end
		local listing: Listing? = nil
		if not retry(function()
			listing = store:GetAsync("listing/" .. listingId) :: Listing?
		end) then
			return false, "unavailable"
		end
		if listing == nil then
			return false, "missing"
		end
		if listing.state == "settled" then
			return true, "already"
		end
		if listing.state ~= "claimed" or listing.owed == nil then
			return false, "not claimed"
		end
		local seller, owed = listing.seller, listing.owed
		-- The credit is keyed by listing id, so writing it twice is one credit.
		if
			not retry(function()
				mailbox:UpdateAsync(tostring(seller), function(old: unknown): unknown
					local mail = if type(old) == "table" then old :: { [string]: number } else {}
					mail[listingId] = owed
					return mail
				end)
			end)
		then
			return false, "unavailable"
		end
		if
			not retry(function()
				store:UpdateAsync("listing/" .. listingId, function(old: unknown): unknown
					local current = old :: Listing?
					if current == nil or current.state ~= "claimed" then
						return nil
					end
					current.state = "settled"
					return current
				end)
			end)
		then
			return false, "unavailable"
		end
		local nudge = rules.nudge
		if nudge ~= nil then
			pcall(nudge, seller)
		end
		return true, "settled"
	end

	return ledger
end

return ExchangeLedger
```

The mailbox side lives in the game, not in the ledger: on profile load `DataService` reads the seller's mailbox key, adds each entry whose listing id is not in the profile's `exchangeCredits`, saves the profile, and only then removes the entries from the mailbox. If the server dies between the save and the removal, the next load finds the entries again and the saved ids stop a second credit. The `nudge` callback is where `ExchangeService` sends a MessagingService message, so a seller who is online learns about a sale at once instead of at the next load.

## Check yourself

1. Run the red team. All eight lines print `TEST PASS`, then `PASS CODE`.
2. Break your ledger on purpose, one change at a time (`+=` for the credit, a plain `UpdateAsync` replaced by `GetAsync` then write, no retry) and see which vector names it.
3. In Studio with two players (`TRACK_C.md`), list as one and buy as the other, then stop the server between the claim and the settle and join again: the seller still gets paid once.
