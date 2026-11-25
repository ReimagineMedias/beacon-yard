# Capstone part 3 solutions: multi-product receipts and party matchmaking

Starts from `m14-ship`.

Both projects are pure Luau and can be graded in the browser code cells in the lesson OR in Studio, from the server command bar during Play, with the Course Runner:

```lua
game.ServerScriptService.RunGameTests:Invoke("capstone_catalog", "capstone-catalog")
game.ServerScriptService.RunGameTests:Invoke("capstone_party_queue", "capstone-party-queue")
```

---

## Project 5: Multi-product receipt router (`capstone_catalog`)

`challenges/capstone_catalog_work.luau`:

```lua
function ReceiptCatalog.process(
	balance: number,
	seen: { [string]: boolean },
	catalog: Catalog,
	purchaseId: string,
	productId: number,
	saveOk: boolean,
	recordOk: boolean
): (number, string, string?)
	if productId <= 0 then
		return balance, "NotProcessedYet", nil
	end
	local entry = catalog[productId]
	if entry == nil then
		return balance, "NotProcessedYet", nil
	end
	if seen[purchaseId] == true then
		return balance, "PurchaseGranted", nil
	end
	if not saveOk or not recordOk then
		return balance, "NotProcessedYet", nil
	end
	seen[purchaseId] = true
	return balance + entry.coins, "PurchaseGranted", entry.sku
end
```

Why the order matters:

1. Reject `productId <= 0` or unknown catalog entries before touching `seen` or `balance`.
2. Return `PurchaseGranted` with `nil` SKU on a replay so Roblox stops redelivering and analytics does not double-count the sale.
3. If either the profile save (`saveOk`) or the receipt record write (`recordOk`) fails, leave `balance` and `seen` untouched and return `NotProcessedYet` so Roblox safely retries.

The two flags exist so the test can fail each write on purpose. The game itself no longer has two writes: `MonetizationService` saves the purchase id inside the player's profile with the coins (`recentPurchaseIds`, see `ReceiptRules`), so one save carries both facts and a server that stops mid-purchase leaves both or neither. Compare it with this drill after you pass it.

---

## Project 6: Atomic party matchmaking (`capstone_party_queue`)

`challenges/capstone_party_queue_work.luau`:

```lua
function PartyQueue.planMatches(
	parties: { Party },
	now: number,
	maxSize: number,
	minPlayers: number,
	waitSeconds: number
): ({ { number } }, { Party })
	local seen: { [number]: boolean } = {}
	local clean: { Party } = {}
	for _, party in parties do
		local members: { number } = {}
		for _, userId in party.members do
			if not seen[userId] then
				seen[userId] = true
				table.insert(members, userId)
			end
		end
		if #members > 0 then
			table.insert(clean, { members = members, at = party.at })
		end
	end

	local used: { [number]: boolean } = {}
	local matches: { { number } } = {}

	for i = 1, #clean do
		if not used[i] and #clean[i].members <= maxSize then
			local picked = { i }
			local count = #clean[i].members
			local oldest = clean[i].at

			for j = i + 1, #clean do
				if not used[j] and count + #clean[j].members <= maxSize then
					table.insert(picked, j)
					count += #clean[j].members
					oldest = math.min(oldest, clean[j].at)
					if count == maxSize then
						break
					end
				end
			end

			local ready = count == maxSize or (count >= minPlayers and now - oldest >= waitSeconds)
			if ready then
				local match: { number } = {}
				for _, idx in picked do
					used[idx] = true
					for _, userId in clean[idx].members do
						table.insert(match, userId)
					end
				end
				table.insert(matches, match)
			end
		end
	end

	local waiting: { Party } = {}
	for i = 1, #clean do
		if not used[i] then
			table.insert(waiting, clean[i])
		end
	end
	return matches, waiting
end
```
