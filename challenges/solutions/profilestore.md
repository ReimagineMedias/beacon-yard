# ProfileStore, level 3: add a saved field

Starts from `m10-memory`.

The check is `challenges/profilestore.luau`. It reads the live `DataService`, so run it in Studio Play from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("profilestore", "profilestore-new-field")`. The Course Runner requires the test inside the server script's require cache, so it sees the live services. It uses ProfileStore's `Mock`, so it works in an unpublished place too.

With the hand-rolled DataService (`m09`), a new field meant touching the load transform, the save snapshot and the BindToClose copy. With ProfileStore it is the template plus one call that is already there.

1. In `src/server/DataMigration.luau`, add the field to the type and the template:

```lua
export type ProfileData = {
	coins: number,
	speedOwned: boolean,
	legacyImported: boolean,
	dronesDowned: number,
}

function DataMigration.template(): ProfileData
	return {
		coins = 0,
		speedOwned = false,
		legacyImported = false,
		dronesDowned = 0,
	}
end
```

2. Nothing else is needed for old profiles. `DataService` calls `session:Reconcile()` right after `StartSessionAsync`. Reconcile copies every template key the saved data is missing, so a profile saved at `m10` gets `dronesDowned = 0` the next time it loads. It never overwrites a value that is there.

3. To count something, add a function next to `addCoins`:

```lua
function DataService.addDroneDowned(player: Player)
	local data = waitProfile(player)
	if data then
		data.dronesDowned += 1
	end
end
```

Call it where the wrench destroys the drone. ProfileStore saves the change with the rest of `Data`.

Reconcile only fills missing keys. To rename or reshape a field, write a migration step instead, the way `DataMigration.apply` turns the `BeaconYard_v1` record into a profile.
