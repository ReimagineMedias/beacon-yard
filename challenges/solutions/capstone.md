# Capstone solutions

Starts from `m06-drone-wrench`.

Show these after you have tried each project. Each test file stays as it is. Edit only the matching file under `challenges/work/`. Run a test in Studio Play from the server command bar with the Course Runner, `RunGameTests:Invoke("<test>")`. Two of them are course challenges with pass codes, so pass their id as the second argument.

```lua
game.ServerScriptService.RunGameTests:Invoke("capstone_drone")
```

Swap `capstone_drone` for `capstone_daily`, `capstone_pass`, `capstone_leaderboard`, `capstone_receipt`, `capstone_mobile` or `capstone_lobby`. For the last two add the challenge id: `Invoke("capstone_mobile", "capstone-mobile")` and `Invoke("capstone_lobby", "memory-form-matches")`.

## Second drone

`work/capstone_drone.luau`

```lua
function Drone.rayHits(includeTags: { string }, partTag: string): boolean
	for _, tag in includeTags do
		if tag == partTag then
			return true
		end
	end
	return false
end

function Drone.healthAfter(maxHealth: number, damage: number, hits: number): number
	return maxHealth - damage * hits
end
```

Two hits of 34 on 100 health leave 32. Three hits leave -2, which is dead. `Swarm` hits only when that tag is on the include list. The original `Drone` tag still hits. Do not retune `wrench_kill`.

## Daily grant

`work/capstone_daily.luau`

```lua
function Daily.grant(profile: DailyProfile, now: number, interval: number, amount: number): number
	if profile.lastDaily ~= 0 and now - profile.lastDaily < interval then
		return 0
	end
	profile.coins = profile.coins + amount
	profile.lastDaily = now
	return amount
end

function Daily.writeName(): string
	return "UpdateAsync"
end
```

`lastDaily` of 0 means the field was missing, so the first call grants. The next call inside 86400 seconds pays 0. The write name is `UpdateAsync`.

## Pass trail

`work/capstone_pass.luau`

```lua
function Pass.trailOn(serverOwns: boolean, _clientSays: boolean): boolean
	return serverOwns
end

function Pass.speed(baseSpeed: number, _serverOwns: boolean): number
	return baseSpeed
end
```

A client `true` does not enable the trail. Walk speed stays 16 either way. Leave `ProcessReceipt` on the Coin Pack.

## Leaderboard

`work/capstone_leaderboard.luau`

```lua
function Board.sortedScore(profileCoins: number, _clientCoins: number): number
	return profileCoins
end

function Board.coinsIfOrderedThrows(profileCoins: number): number
	return profileCoins
end

function Board.orderedStoreName(profileStore: string): string
	return profileStore .. "_board"
end
```

Profile coins 155 beat a client claim of 9999. A throw leaves 155 in place. `BeaconYard_v1` becomes `BeaconYard_v1_board`.

## Mobile shop

`work/capstone_mobile.luau`

```lua
function Mobile.thumbOk(width: number, height: number): boolean
	return width >= 48 and height >= 48
end

function Mobile.wrenchBindings(): { string }
	return { "Touch", "F", "ButtonR2" }
end
```

47 by 48 fails. Height 10 fails. `WrenchSwing` keeps the touch button, keyboard F, and ButtonR2.

## Receipt

`work/capstone_receipt.luau`

```lua
function Receipt.apply(
	balance: number,
	seen: { [string]: boolean },
	purchaseId: string,
	productId: number,
	expectedProduct: number,
	grant: number
): (number, boolean)
	if productId ~= expectedProduct then
		return balance, false
	end
	if seen[purchaseId] == true then
		return balance, true
	end
	seen[purchaseId] = true
	return balance + grant, true
end
```

The Coin Pack product grants 50 once. The same purchase id returns granted and adds 0. Product 0 adds 0 and returns not granted. Nothing here talks to Roblox, so no Robux move.

## Lobby queue (from scratch)

`work/capstone_lobby.luau`

```lua
function Lobby.formMatches(queue: { number }, size: number, minPlayers: number): ({ { number } }, { number })
	local seen: { [number]: boolean } = {}
	local unique: { number } = {}
	for _, userId in queue do
		if not seen[userId] then
			seen[userId] = true
			table.insert(unique, userId)
		end
	end
	local matches: { { number } } = {}
	local index = 1
	while #unique - index + 1 >= size do
		table.insert(matches, table.move(unique, index, index + size - 1, 1, {}))
		index += size
	end
	local leftover = table.move(unique, index, #unique, 1, {})
	if #leftover > 0 and #leftover >= minPlayers then
		table.insert(matches, leftover)
		leftover = {}
	end
	return matches, leftover
end
```

Duplicates are dropped first, in join order. Full matches of `size` come next, then a leftover of at least `minPlayers` starts as a smaller match. `table.move` copies into new tables, so the caller's queue is untouched. At `m11-two-places` this function runs in the lobby place: each match gets a fresh GUID from `HttpService:GenerateGUID(false)`, set as `TeleportOptions.ReservedServerId`, and `TeleportService:TeleportAsync` sends the players. `ReserveServer` and `ReserveServerAsync` are deprecated, so do not use them. The remaining ids stay in the queue.

Passes: `two_full`, `leftover_starts`, `leftover_waits`, `duplicates_once`, `empty_queue`, `queue_untouched`.
