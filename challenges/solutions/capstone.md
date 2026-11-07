# Capstone solutions

Starts from `m06-drone-wrench`.

Show these after you have tried each project. Each test file stays as it is. Edit only the matching file under `challenges/work/`. None of these run from `RunGameTests`.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.capstone_drone)
challenge.run(nil)
```

Swap `capstone_drone` for `capstone_daily`, `capstone_pass`, `capstone_leaderboard`, `capstone_mobile`, or `capstone_receipt`.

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
