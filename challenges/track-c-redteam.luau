--!strict

-- Starts from track/c-exchange (the Track C starter branch). This file is pure,
-- so it also runs from m14-ship.
-- Level 3 check for Track C, the exchange. It reads the learner file
-- work/exchange_ledger.luau and attacks it with eight vectors. Nothing needs
-- a place: the stores are mocks, so it runs in Studio or in Lune.
--
-- The mock store keeps plain data, and refuses what a real DataStore refuses
-- (NaN, infinity, functions, mixed keys). It can break a call in three ways at
-- any call a ledger method makes: the call throws before it writes, it throws
-- after the write committed, or UpdateAsync runs the transform twice because
-- another writer got in first. It can also run a second server's whole
-- purchase, or a concurrent edit, just before any call. The vectors run every
-- scenario once for each call position.
--
-- A small simulated game plays the ExchangeService part: it takes items out of
-- the seller before a listing, pays the buyer's coins and hands over the item
-- once per purchaseId after a claim, settles claimed listings again when it
-- restarts, applies each seller's mailbox once per listing id, and presses Buy
-- again after a failure. A vector passes only when no item and no coin is
-- duplicated or lost. A listing the ledger accepted must also still be
-- sellable afterwards.
--
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("track-c-redteam", "track-c-redteam") (see challenges/README.md),
-- or on a laptop with `lune run scripts/lune/run-challenge track-c-redteam exchange_ledger`.

type Store = {
	GetAsync: (self: Store, key: string) -> unknown,
	UpdateAsync: (self: Store, key: string, transform: (old: unknown) -> unknown) -> unknown,
}

type Offer = { item: string, qty: number, price: number }

type Options = {
	canTrade: ((userId: number) -> boolean)?,
	nudge: ((sellerId: number) -> ())?,
	sleep: ((seconds: number) -> ())?,
}

type Ledger = {
	list: (self: Ledger, sellerId: number, item: string, qty: number, price: number) -> (boolean, string),
	claim: (self: Ledger, listingId: string, buyerId: number, purchaseId: string, offer: Offer?) -> (boolean, string),
	settle: (self: Ledger, listingId: string) -> (boolean, string),
}

type LedgerModule = {
	new: (store: Store, mailbox: Store, options: Options?) -> Ledger,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local ExchangeLedger = require(script.Parent:WaitForChild("work"):WaitForChild("exchange_ledger")) :: LedgerModule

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

-- The documented limits of a listing.
local MAX_QTY = 999
local MAX_PRICE = 1000000
local START_COINS = 5000000
local START_ITEMS = 5000
local ITEM = "Wrench"

local SELLER = 1001
local SELLER_RESTRICTED = 1002
local BUYER_A = 2001
local BUYER_B = 2002
local PROBE = 9001
local PLAYERS = { SELLER, SELLER_RESTRICTED, BUYER_A, BUYER_B, PROBE }

-- Mock store ------------------------------------------------------------

type Fault = { at: number, kind: string }
type Hook = { at: number, fn: () -> () }

type World = {
	-- Store calls made through the mocks so far (calls inside a hook do not count).
	ops: number,
	fault: Fault?,
	hook: Hook?,
	inHook: boolean,
}

type MockStore = Store & { data: { [string]: unknown } }

-- A deep copy that refuses what DataStores refuse.
local function plain(value: unknown, path: string): unknown
	local kind = type(value)
	if kind == "string" or kind == "boolean" then
		return value
	elseif kind == "number" then
		local n = value :: number
		if n ~= n or n == math.huge or n == -math.huge then
			error("DataStore cannot store " .. tostring(n) .. " (" .. path .. ")", 0)
		end
		return n
	elseif kind == "table" then
		local source = value :: { [string]: unknown }
		local count = 0
		for _ in source do
			count += 1
		end
		if count == #(value :: { unknown }) then
			local array: { unknown } = {}
			for index, item in value :: { unknown } do
				array[index] = plain(item, path .. "[" .. index .. "]")
			end
			return array
		end
		local copy: { [string]: unknown } = {}
		for key, item in source do
			if type(key) ~= "string" then
				error("DataStore tables need string keys (" .. path .. ")", 0)
			end
			copy[key] = plain(item, path .. "." .. key)
		end
		return copy
	elseif value == nil then
		return nil
	end
	error("DataStore cannot store a " .. kind .. " (" .. path .. ")", 0)
end

local function newStore(world: World, name: string): MockStore
	local data: { [string]: unknown } = {}
	local store = { data = data } :: MockStore

	-- Counts the call, runs a due hook, and says which fault is due.
	local function step(): string?
		if world.inHook then
			return nil
		end
		world.ops += 1
		local hook = world.hook
		if hook ~= nil and hook.at == world.ops then
			world.hook = nil
			world.inHook = true
			hook.fn()
			world.inHook = false
		end
		local fault = world.fault
		if fault ~= nil and fault.at == world.ops then
			world.fault = nil
			return fault.kind
		end
		return nil
	end

	function store.GetAsync(_self: Store, key: string): unknown
		local fault = step()
		if fault == "before" or fault == "after" then
			error("DataStore request was not successful: GetAsync " .. name .. "/" .. key, 0)
		end
		return plain(data[key], key)
	end

	function store.UpdateAsync(_self: Store, key: string, transform: (old: unknown) -> unknown): unknown
		local fault = step()
		if fault == "before" then
			error("DataStore request was not successful: UpdateAsync " .. name .. "/" .. key, 0)
		end
		if fault == "conflict" then
			-- Another writer got in first: the transform ran on a value that
			-- is gone, and its answer is thrown away.
			transform(plain(data[key], key))
		end
		local result = transform(plain(data[key], key))
		if result ~= nil then
			data[key] = plain(result, key)
		end
		if fault == "after" then
			error("DataStore request was not successful after the write: " .. name .. "/" .. key, 0)
		end
		return plain(result, key)
	end

	return store
end

-- True when the value mentions this number or this text anywhere inside.
local function mentions(value: unknown, number: number, text: string): boolean
	if type(value) == "number" then
		return value == number
	elseif type(value) == "string" then
		return string.find(value, text, 1, true) ~= nil
	elseif type(value) == "table" then
		for key, item in value :: { [string]: unknown } do
			if mentions(key, number, text) or mentions(item, number, text) then
				return true
			end
		end
	end
	return false
end

-- Sets every numeric `price` field to 1 in records that do not mention the
-- buyer or the purchase: a listing that somebody else edited.
local function swapPrices(value: unknown, buyer: number, purchase: string)
	if type(value) ~= "table" or mentions(value, buyer, purchase) then
		return
	end
	local record = value :: { [string]: unknown }
	if type(record.price) == "number" then
		record.price = 1
	end
	for _, item in record do
		swapPrices(item, buyer, purchase)
	end
end

-- Simulated game ----------------------------------------------------------

type Profile = {
	coins: number,
	items: number,
	purchases: { [string]: boolean },
	applied: { [string]: boolean },
}

type Listing = {
	id: string,
	seller: number,
	qty: number,
	price: number,
	deliveries: number,
}

type Sim = {
	world: World,
	store: MockStore,
	mailbox: MockStore,
	ledgers: { Ledger },
	profiles: { [number]: Profile },
	listings: { Listing },
	problems: { string },
	mainOps: number,
	coins0: number,
	items0: number,
}

local function problem(sim: Sim, text: string)
	if table.find(sim.problems, text) == nil then
		table.insert(sim.problems, text)
	end
end

local function newSim(restricted: { [number]: boolean }?): Sim
	local world: World = { ops = 0, fault = nil, hook = nil, inHook = false }
	local store = newStore(world, "listings")
	local mailbox = newStore(world, "mailbox")
	local options: Options = {
		canTrade = function(userId: number): boolean
			return restricted == nil or restricted[userId] ~= true
		end,
		nudge = function(_sellerId: number) end,
		sleep = function(_seconds: number) end,
	}
	local profiles: { [number]: Profile } = {}
	for _, id in PLAYERS do
		profiles[id] = { coins = START_COINS, items = START_ITEMS, purchases = {}, applied = {} }
	end
	return {
		world = world,
		store = store,
		mailbox = mailbox,
		ledgers = {
			ExchangeLedger.new(store, mailbox, options),
			ExchangeLedger.new(store, mailbox, options),
		},
		profiles = profiles,
		listings = {},
		problems = {},
		mainOps = 0,
		coins0 = START_COINS * #PLAYERS,
		items0 = START_ITEMS * #PLAYERS,
	}
end

-- A ledger method must not throw and must answer a boolean and a reason.
local function call(sim: Sim, name: string, fn: () -> (boolean, string)): (boolean, string)
	local ran, ok, reason = pcall(fn)
	if not ran then
		problem(sim, name .. " threw: " .. tostring(ok))
		return false, "threw"
	end
	if type(ok) ~= "boolean" then
		problem(sim, name .. " must return a boolean first")
		return false, "bad"
	end
	return ok, tostring(reason)
end

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) ~= math.huge
end

-- The seller's server takes the items out, then asks the ledger.
local function list(
	sim: Sim,
	server: number,
	seller: unknown,
	qty: unknown,
	price: unknown,
	item: unknown?
): (boolean, string)
	local profile = if type(seller) == "number" then sim.profiles[seller] else nil
	-- The service only escrows what the seller owns.
	local sane = profile ~= nil
		and isWhole(qty)
		and isWhole(price)
		and (qty :: number) >= 1
		and (qty :: number) <= profile.items
		and (price :: number) >= 1
	if sane and profile ~= nil then
		profile.items -= qty :: number
	end
	local ledger = sim.ledgers[server]
	local ok, value = call(sim, "list", function()
		return ledger:list(
			seller :: number,
			(if item == nil then ITEM else item) :: string,
			qty :: number,
			price :: number
		)
	end)
	if ok then
		if not sane then
			problem(sim, string.format("list accepted qty=%s price=%s", tostring(qty), tostring(price)))
			return true, value
		end
		table.insert(
			sim.listings,
			{ id = value, seller = seller :: number, qty = qty :: number, price = price :: number, deliveries = 0 }
		)
	elseif sane and profile ~= nil then
		profile.items += qty :: number
	end
	return ok, value
end

local function offerOf(listing: Listing): Offer
	return { item = ITEM, qty = listing.qty, price = listing.price }
end

-- The buyer's server: claim, then pay and hand over once per purchaseId, then settle.
local function buy(sim: Sim, server: number, buyer: number, listing: Listing, purchaseId: string): (boolean, string)
	local profile = sim.profiles[buyer]
	local offer = offerOf(listing)
	if profile.coins < offer.price then
		return false, "poor"
	end
	local ledger = sim.ledgers[server]
	local ok, reason = call(sim, "claim", function()
		return ledger:claim(listing.id, buyer, purchaseId, offer)
	end)
	if not ok then
		return false, reason
	end
	if not profile.purchases[purchaseId] then
		profile.purchases[purchaseId] = true
		profile.coins -= offer.price
		profile.items += offer.qty
		listing.deliveries += 1
	end
	call(sim, "settle", function()
		return ledger:settle(listing.id)
	end)
	return true, reason
end

-- Pressing Buy again with the same receipt after a failure.
local function buyAgain(
	sim: Sim,
	server: number,
	buyer: number,
	listing: Listing,
	purchaseId: string
): (boolean, string)
	local ok, reason = buy(sim, server, buyer, listing, purchaseId)
	if not ok then
		ok, reason = buy(sim, server, buyer, listing, purchaseId)
	end
	return ok, reason
end

-- A restart sweeps the claims it finds and settles them.
local function sweep(sim: Sim)
	for _, listing in sim.listings do
		if listing.deliveries >= 1 then
			for _ = 1, 3 do
				local ok = call(sim, "settle", function()
					return sim.ledgers[1]:settle(listing.id)
				end)
				if ok then
					break
				end
			end
		end
	end
end

-- The seller's profile loads: each mailbox entry is applied once per listing
-- id, then removed. `remove` false is a crash before the removal.
local function applyMail(sim: Sim, remove: boolean)
	for _, seller in PLAYERS do
		local key = tostring(seller)
		local mail = sim.mailbox.data[key]
		if type(mail) == "table" then
			local profile = sim.profiles[seller]
			for id, amount in mail :: { [string]: unknown } do
				if type(amount) ~= "number" or amount ~= amount or amount < 0 then
					problem(sim, "the mailbox holds a credit that is not a positive number: " .. tostring(amount))
				elseif not profile.applied[id] then
					profile.applied[id] = true
					profile.coins += amount
				end
			end
			if remove then
				sim.mailbox.data[key] = nil
			end
		end
	end
end

-- Every listing nobody bought must still be sellable.
local function probe(sim: Sim)
	for _, listing in sim.listings do
		if listing.deliveries == 0 then
			local ok, reason = buyAgain(sim, 1, PROBE, listing, "probe-" .. listing.id)
			if not ok then
				problem(sim, string.format("listing %s can no longer be sold (%s)", listing.id, reason))
			end
		end
	end
end

local function verify(sim: Sim)
	local items, coins = 0, 0
	for _, profile in sim.profiles do
		items += profile.items
		coins += profile.coins
	end
	local escrow = 0
	for _, listing in sim.listings do
		if listing.deliveries > 1 then
			problem(sim, string.format("listing %s was handed to %d buyers", listing.id, listing.deliveries))
		end
		if listing.deliveries == 0 then
			escrow += listing.qty
		end
	end
	if items + escrow ~= sim.items0 then
		problem(sim, string.format("items: started with %d, now %d", sim.items0, items + escrow))
	end
	if coins ~= sim.coins0 then
		problem(sim, string.format("coins: started with %d, now %d", sim.coins0, coins))
	end
end

-- Settles, applies the mail (once with a crash before the removal),
-- optionally probes, then checks the books.
local function finish(sim: Sim, probing: boolean)
	sim.mainOps = sim.world.ops
	sweep(sim)
	applyMail(sim, false)
	applyMail(sim, true)
	if probing then
		probe(sim)
	end
	sweep(sim)
	applyMail(sim, false)
	applyMail(sim, true)
	applyMail(sim, true)
	verify(sim)
end

-- A valid listing is expected to work; say so when it does not.
local function mustList(sim: Sim, seller: number, qty: number, price: number): Listing?
	local ok, id = list(sim, 1, seller, qty, price)
	if not ok then
		problem(
			sim,
			string.format("a valid listing was refused (%s); a single failed store call must not make list give up", id)
		)
		return nil
	end
	return sim.listings[#sim.listings]
end

local function summary(problems: { string }, limit: number): string
	local shown: { string } = {}
	for index = 1, math.min(#problems, limit) do
		table.insert(shown, problems[index])
	end
	return table.concat(shown, " | ")
end

-- Runs `scenario` clean, then once for every store call position and every
-- fault kind. Returns what went wrong.
local function matrix(scenario: (Sim) -> (), kinds: { string }): { string }
	local found: { string } = {}
	local clean = newSim(nil)
	scenario(clean)
	for _, text in clean.problems do
		table.insert(found, "clean run: " .. text)
	end
	for position = 1, clean.mainOps do
		for _, kind in kinds do
			local sim = newSim(nil)
			sim.world.fault = { at = position, kind = kind }
			scenario(sim)
			for _, text in sim.problems do
				table.insert(found, string.format("call %d %s: %s", position, kind, text))
			end
		end
	end
	return found
end

-- Vectors ------------------------------------------------------------------

-- 1. Disconnect mid-commit, and 3. double confirm, each run as a matrix.
local function happyPath(sim: Sim)
	local listing = mustList(sim, SELLER, 3, 100)
	if listing == nil then
		sim.mainOps = sim.world.ops
		return
	end
	local ok, reason = buyAgain(sim, 1, BUYER_A, listing, "PA")
	if not ok then
		problem(sim, "a valid purchase was refused even when repeated (" .. reason .. ")")
	end
	finish(sim, true)
end

local function doubleConfirm(sim: Sim)
	local listing = mustList(sim, SELLER, 2, 250)
	if listing == nil then
		sim.mainOps = sim.world.ops
		return
	end
	local ok, reason = buyAgain(sim, 1, BUYER_A, listing, "PA")
	if not ok then
		problem(sim, "a valid purchase was refused even when repeated (" .. reason .. ")")
	end
	-- Confirm again and again, from both servers.
	for server = 1, 2 do
		local again, why = buy(sim, server, BUYER_A, listing, "PA")
		if not again then
			problem(sim, "confirming the same purchase again was refused (" .. why .. ")")
		end
		call(sim, "settle", function()
			return sim.ledgers[server]:settle(listing.id)
		end)
	end
	finish(sim, true)
end

-- Counts the store calls one buyer's purchase makes, from a clean run.
local function claimCalls(): number
	local sim = newSim(nil)
	local listing = mustList(sim, SELLER, 3, 100)
	if listing == nil then
		return 0
	end
	sim.world.ops = 0
	buyAgain(sim, 1, BUYER_A, listing, "PA")
	return sim.world.ops
end

-- Runs A's purchase of a fresh listing with `hookFor` due before each of its
-- store calls, one run per position. Returns what went wrong.
local function attacked(hookFor: (Sim, Listing) -> () -> (), check: (Sim, number) -> ()): { string }
	local found: { string } = {}
	local calls = claimCalls()
	if calls == 0 then
		return { "a valid listing was refused" }
	end
	for position = 1, calls do
		local sim = newSim(nil)
		local listing = mustList(sim, SELLER, 3, 100)
		if listing == nil then
			return sim.problems
		end
		sim.world.ops = 0
		sim.world.hook = { at = position, fn = hookFor(sim, listing) }
		local bought = if buyAgain(sim, 1, BUYER_A, listing, "PA") then 1 else 0
		check(sim, bought)
		for _, text in sim.problems do
			table.insert(found, string.format("call %d: %s", position, text))
		end
	end
	return found
end

-- 2. Cross-server steal: before each call of A's purchase, B's whole purchase
-- of the same listing runs on another server.
local function stealVector(): { string }
	local bought = 0
	return attacked(function(sim: Sim, listing: Listing)
		bought = 0
		return function()
			if buyAgain(sim, 2, BUYER_B, listing, "PB") then
				bought += 1
			end
		end
	end, function(sim: Sim, mine: number)
		finish(sim, false)
		if bought + mine ~= 1 then
			problem(sim, string.format("%d buyers got the same listing", bought + mine))
		end
	end)
end

-- 5. Offer swap: before each call of A's purchase, someone edits the price of
-- the listing A saw. A pays the price it saw, so the seller must be paid that
-- price or A must be refused.
local function swapVector(): { string }
	return attacked(function(sim: Sim, _listing: Listing)
		return function()
			for _, value in sim.store.data do
				swapPrices(value, BUYER_A, "PA")
			end
		end
	end, function(sim: Sim, _mine: number)
		finish(sim, false)
	end)
end

-- 6. Receipt replay: one purchaseId buys one listing, for one buyer.
local function replayVector(): { string }
	local sim = newSim(nil)
	local first = mustList(sim, SELLER, 3, 100)
	local second = mustList(sim, SELLER, 2, 200)
	if first == nil or second == nil then
		return sim.problems
	end
	local ok, reason = buyAgain(sim, 1, BUYER_A, first, "P1")
	if not ok then
		problem(sim, "a valid purchase was refused (" .. reason .. ")")
	end
	if buy(sim, 1, BUYER_A, second, "P1") then
		problem(sim, "the receipt P1 paid for a second listing")
	end
	local again, why = buy(sim, 1, BUYER_A, first, "P1")
	if not again then
		problem(sim, "replaying a receipt for its own listing must be ok and change nothing (" .. why .. ")")
	end
	if buy(sim, 2, BUYER_B, first, "P1") then
		problem(sim, "another buyer used somebody else's receipt")
	end
	finish(sim, true)
	return sim.problems
end

local BAD_NUMBERS: { { unknown } } = {
	{ 0, 100 },
	{ -1, 100 },
	{ 1, 0 },
	{ 1, -5 },
	{ 0 / 0, 100 },
	{ 1, 0 / 0 },
	{ math.huge, 100 },
	{ 1, math.huge },
	{ -math.huge, 100 },
	{ 1, -math.huge },
	{ 1.5, 100 },
	{ 1, 2.5 },
	{ "5", 100 },
	{ 1, "100" },
	{ true, 100 },
	{ 1, true },
}

-- 4. Negative or NaN quantity or price (and other things that are not a count).
local function numbersVector(): { string }
	local sim = newSim(nil)
	local control = mustList(sim, SELLER, 3, 100)
	for _, pair in BAD_NUMBERS do
		-- list records a problem itself when the ledger accepts one.
		list(sim, 1, SELLER, pair[1], pair[2])
	end
	for _, id in { 0, 0 / 0, 1.5, math.huge } do
		if list(sim, 1, id, 1, 10) then
			problem(sim, "list accepted a seller id of " .. tostring(id))
		end
	end
	for _, item in { "", 7 } do
		if list(sim, 1, SELLER, 1, 10, item) then
			problem(sim, "list accepted an item named " .. tostring(item))
		end
	end
	if control ~= nil then
		buyAgain(sim, 1, BUYER_A, control, "PA")
	end
	finish(sim, true)
	return sim.problems
end

-- 7. Overflow: the limits are exact, and nothing past them gets in.
local function overflowVector(): { string }
	local sim = newSim(nil)
	local atCap = mustList(sim, SELLER, MAX_QTY, MAX_PRICE)
	for _, qty in { MAX_QTY + 1, 2 ^ 31, 2 ^ 53, 1e300 } do
		if list(sim, 1, SELLER, qty, 10) then
			problem(sim, "list accepted a quantity of " .. tostring(qty))
		end
	end
	for _, price in { MAX_PRICE + 1, 2 ^ 31, 2 ^ 53, 1e300 } do
		if list(sim, 1, SELLER, 1, price) then
			problem(sim, "list accepted a price of " .. tostring(price))
		end
	end
	if atCap ~= nil then
		local ok, reason = buyAgain(sim, 1, BUYER_A, atCap, "PA")
		if not ok then
			problem(sim, "a listing at the limits could not be bought (" .. reason .. ")")
		end
	end
	finish(sim, true)
	return sim.problems
end

-- 8. Restricted-region bypass: a seller or buyer who may not trade.
local function restrictedVector(): { string }
	local sim = newSim({ [SELLER_RESTRICTED] = true, [BUYER_B] = true })
	if list(sim, 1, SELLER_RESTRICTED, 1, 10) then
		problem(sim, "a seller who may not trade could list")
	end
	local listing = mustList(sim, SELLER, 3, 100)
	if listing ~= nil then
		if buyAgain(sim, 2, BUYER_B, listing, "PB") then
			problem(sim, "a buyer who may not trade could buy")
		end
		local ok, reason = buyAgain(sim, 1, BUYER_A, listing, "PA")
		if not ok then
			problem(sim, "a buyer who may trade was refused (" .. reason .. ")")
		end
	end
	finish(sim, true)
	return sim.problems
end

local function run(ctx: ChallengeCtx?)
	local function report(name: string, problems: { string })
		expect(ctx, name, #problems == 0, summary(problems, 3))
	end
	report("disconnect_mid_commit", matrix(happyPath, { "before", "after", "conflict" }))
	report("cross_server_steal", stealVector())
	report("double_confirm", matrix(doubleConfirm, { "before", "after", "conflict" }))
	report("bad_numbers", numbersVector())
	report("offer_swap", swapVector())
	report("receipt_replay", replayVector())
	report("overflow", overflowVector())
	report("restricted_region", restrictedVector())
	print("TEST SUITE DONE")
end

return {
	name = "track-c-redteam",
	milestone = "m14-ship",
	run = run,
}
