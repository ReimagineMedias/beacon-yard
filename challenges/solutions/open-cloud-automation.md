# Open Cloud automation level 3: read a profile from outside

Starts from `m14-ship`.

The check is `challenges/open-cloud-automation.luau`. It is not part of the default suite. You edit `challenges/work/profile_reader.luau`. No API key is needed: the test checks the URL and the parsing, the two parts of the admin tool that are easiest to get wrong.

Run it in Studio Play from the server command bar with the Course Runner:

```lua
game.ServerScriptService.RunGameTests:Invoke("open-cloud-automation", "open-cloud-automation")
```

At `m14-ship` the profile is not a flat record. `DataService` opens a ProfileStore in the data store `Config.PROFILE_STORE_NAME` (`BeaconYard_v2`), and the key is `Player_<UserId>`. ProfileStore wraps the game's fields in an envelope: `value.Data` has `coins`, `speedOwned` and the other template fields, and `value.MetaData.ActiveSession` is a table (`{ PlaceId, JobId, SessionId }`) while a server holds the profile and is missing after the profile is released. The flat `BeaconYard_v1` record with `sessionJob` and `sessionAt` belongs to `m06` to `m09` and to the one-time import.

- `cloud_url`: the Open Cloud v2 Get Data Store Entry path for `BeaconYard_v2` and `Player_42`. The stock file builds the older v1 `standard-datastores` URL, which the reference marks as beta and points to the v2 endpoints instead.
- `cloud_live_lock`, `cloud_released`: a profile is locked when `MetaData.ActiveSession` is a table. There is no time rule: ProfileStore's lock is the session itself, and a new server only takes it over after the holder releases it or stops answering.
- `cloud_envelope_only`: read `coins` and `speedOwned` from `value.Data` only. A flat record at the top of `value` is not a profile and reads as blank.
- `cloud_bad_value`, `cloud_no_value`: wrong types or a missing value read as a blank profile instead of throwing.

## Sketch

`work/profile_reader.luau`

```lua
export type Summary = {
	coins: number,
	speedOwned: boolean,
	locked: boolean,
}

local ProfileReader = {}

local BASE = "https://apis.roblox.com/cloud/v2"

function ProfileReader.entryUrl(universeId: number, dataStore: string, key: string): string
	return string.format("%s/universes/%d/data-stores/%s/entries/%s", BASE, universeId, dataStore, key)
end

function ProfileReader.summarize(entry: { [string]: any }): Summary
	local value = entry.value
	local envelope: { [string]: any } = if type(value) == "table" then value else {}
	local data: { [string]: any } = if type(envelope.Data) == "table" then envelope.Data else {}
	local meta: { [string]: any } = if type(envelope.MetaData) == "table" then envelope.MetaData else {}
	local coins = if type(data.coins) == "number" then data.coins else 0
	local speedOwned = data.speedOwned == true
	local locked = type(meta.ActiveSession) == "table"
	return { coins = coins, speedOwned = speedOwned, locked = locked }
end

return ProfileReader
```

The same two functions work in a Lune script: `entryUrl(universeId, "BeaconYard_v2", "Player_" .. userId)`. Lune's `net.request` fetches the URL with your key in the `x-api-key` header, `serde.decode("json", response.body)` gives the entry table, and `summarize` reads it. Keep the key in an environment variable, never in the file. If the profile is locked, a support tool reads it and does not write to it.
