--!strict

-- The seller's side of the exchange (Track C). When a listing is settled,
-- the ledger writes the coins owed into the seller's mailbox key:
-- { [listingId] = coins }. DataService applies the mailbox when the
-- seller's profile loads, and ExchangeService again when a MessagingService
-- nudge says a sale happened. Nothing here may pay twice, because the same
-- entry can be seen again after a crash, from another server, or after a
-- retried settle. The rule is the receipt rule: the profile keeps the ids it
-- has paid (exchangeCredits, the last LIMIT), and an id in that list pays
-- nothing. This module is pure so a spec can feed it any mailbox.

local ExchangeMail = {}

-- How many paid listing ids a profile remembers.
ExchangeMail.LIMIT = 200

local function isCoins(value: unknown): boolean
	return typeof(value) == "number" and value == value and value > 0 and value % 1 == 0 and value < 2 ^ 31
end

-- The ids in `mail` that are not in `paid`, in sorted order, and the coins
-- they are worth. Entries that are not a positive whole number of coins
-- are skipped.
function ExchangeMail.collect(mail: unknown, paid: { string }): ({ string }, number)
	local ids: { string } = {}
	local total = 0
	if typeof(mail) ~= "table" then
		return ids, total
	end
	for id, amount in mail :: { [string]: unknown } do
		if typeof(id) == "string" and isCoins(amount) and table.find(paid, id) == nil then
			table.insert(ids, id)
			total += amount :: number
		end
	end
	table.sort(ids)
	return ids, total
end

-- Adds `ids` to the end of `paid`, dropping the oldest past LIMIT.
function ExchangeMail.remember(paid: { string }, ids: { string })
	for _, id in ids do
		table.insert(paid, id)
	end
	while #paid > ExchangeMail.LIMIT do
		table.remove(paid, 1)
	end
end

-- The mailbox without the entries in `paid`: what to write back after the
-- profile has them.
function ExchangeMail.without(mail: unknown, paid: { string }): { [string]: unknown }
	local left: { [string]: unknown } = {}
	if typeof(mail) ~= "table" then
		return left
	end
	for id, amount in mail :: { [string]: unknown } do
		if typeof(id) == "string" and table.find(paid, id) == nil then
			left[id] = amount
		end
	end
	return left
end

return ExchangeMail
