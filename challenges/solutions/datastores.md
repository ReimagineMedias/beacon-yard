# DataStores level 3: a daily reward

Starts from `m06-drone-wrench`.

The check is `challenges/datastores.luau`. It is not part of the default suite. Run it from the server script's require cache, the same way `RunGameTests` runs. A command-bar require sees an empty profile.

```lua
local dailyChallenge = require(ReplicatedStorage:WaitForChild("GameTests"):WaitForChild("challenges"):WaitForChild("datastores"))
local dailyRunner = Instance.new("BindableFunction")
dailyRunner.Name = "RunDatastoreChallenge"
dailyRunner.Parent = ServerScriptService
function dailyRunner.OnInvoke()
	dailyChallenge.run(nil)
	return "ran"
end
```

Paste that under the existing test bindable in `src/server/init.server.luau`. Play, invoke `RunDatastoreChallenge`, then delete the runner.

## Contract

`DataService.claimDaily(player)` returns `granted, coins`.

The day index is `workspace.TestDailyDay` when that attribute is a number. Otherwise it is `math.floor(os.time() / 86400)`. The test sets the attribute to `2000`, calls twice, then sets `2001` and calls once. The first call of a day adds 15 coins. The second call of the same day adds nothing.

The stored row in `BeaconYard_v1` keeps `lastDailyDay`. `claim` must load that number and write it back, or the test's final `claimUser` wipes the stamp.

## Sketch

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
	local profile = profiles[player]
	if profile == nil then
		return false, 0
	end
	local day = dailyDay()
	if profile.lastDailyDay == day then
		return false, profile.coins
	end
	profile.lastDailyDay = day
	profile.coins += DAILY_COINS
	-- push leaderstats the same way addCoins does
	local saved = DataService.save(player)
	if not saved then
		profile.coins -= DAILY_COINS
		profile.lastDailyDay = nil
		return false, profile.coins
	end
	return true, profile.coins
end
```

`saveUser` has to put `lastDailyDay` on the snapshot and on the table returned inside `UpdateAsync`. `claim` copies `lastDailyDay` only when it is a number, and the transform writes that number back with `coins` and `speedOwned`. `BindToClose` must copy the field too, or a shutdown save drops it.

`pushCoins` is local. Either call the same IntValue write `addCoins` uses, or call `addCoins` and set `lastDailyDay` before `save`. Do not add the 15 twice.
