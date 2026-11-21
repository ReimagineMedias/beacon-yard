# DataStores level 3: a daily reward

Starts from `m14-ship`, which includes the Course Runner and the ProfileStore-backed `DataService`.

The check is `challenges/datastores.luau`. It requires a published place with **Enable Studio Access to API Services** switched on, because it verifies that the daily reward actually lands in the DataStore. Press Play, switch the command bar to the server, and run:

```lua
game.ServerScriptService.RunGameTests:Invoke("datastores", "datastores-daily")
```

## Contract

`DataService.claimDaily(player)` returns `granted, coins`.

The day index is `workspace.TestDailyDay` when that attribute is a number. Otherwise it is `math.floor(os.time() / 86400)`. The test clears `lastDailyDay`, sets the attribute to `2000`, calls twice, then sets `2001` and calls once. The first call of a day adds 15 coins, updates `leaderstats.Coins`, stores `lastDailyDay` on the profile, and saves with `DataService.save(player)`. The second call of the same day adds nothing.

Finally, the test reads the stored record back from the DataStore via `DataService.readSaved(player.UserId)` and checks that both `lastDailyDay` and the updated `coins` persisted.

## Sketch

1. Add `lastDailyDay: number?` to `ProfileData` in `src/server/DataMigration.luau` so strict Luau allows the field on profiles.
2. Add `claimDaily` to `src/server/DataService.luau`:

```lua
local DAILY_COINS = 15

local function dailyDay(): number
	local override = workspace:GetAttribute("TestDailyDay")
	if typeof(override) == "number" then
		return override
	end
	return math.floor(os.time() / 86400)
end

function DataService.claimDaily(player: Player): (boolean, number)
	local data = waitProfile(player)
	if data == nil then
		return false, 0
	end
	local day = dailyDay()
	if data.lastDailyDay == day then
		return false, data.coins
	end
	local previousDay = data.lastDailyDay
	data.lastDailyDay = day
	data.coins += DAILY_COINS
	pushCoins(player)
	local saved = DataService.save(player)
	if not saved then
		data.coins -= DAILY_COINS
		data.lastDailyDay = previousDay
		pushCoins(player)
		return false, data.coins
	end
	return true, data.coins
end
```

Notice the rollback if `DataService.save(player)` returns `false`: if the write fails or DataStore access is unavailable, `claimDaily` reverts both `coins` and `lastDailyDay` and pushes the reverted balance back to `leaderstats`.
