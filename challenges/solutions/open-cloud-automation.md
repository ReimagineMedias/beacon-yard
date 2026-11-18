# Open Cloud automation level 3: read a profile from outside

Starts from `m06-drone-wrench`.

The check is `challenges/open-cloud-automation.luau`. It is not part of the default suite. You edit `challenges/work/profile_reader.luau`. No API key is needed: the test checks the URL and the parsing, the two parts of the admin tool that are easiest to get wrong.

```lua
require(game.ReplicatedStorage.GameTests.challenges["open-cloud-automation"]).run(nil)
```

- `cloud_url`: the Open Cloud v2 Get Data Store Entry path. The stock file builds the older v1 `standard-datastores` URL, which the reference marks as beta and points to the v2 endpoints instead.
- `cloud_live_lock`, `cloud_stale_lock`, `cloud_released`: a record is locked only when `sessionJob` is a non-empty string and `sessionAt` is less than 45 seconds old. That is the rule `lockHeld` uses in `DataService`.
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

ProfileReader.LOCK_SECONDS = 45

local BASE = "https://apis.roblox.com/cloud/v2"

function ProfileReader.entryUrl(universeId: number, dataStore: string, key: string): string
	return string.format("%s/universes/%d/data-stores/%s/entries/%s", BASE, universeId, dataStore, key)
end

function ProfileReader.summarize(entry: { [string]: any }, now: number): Summary
	local value = entry.value
	local record: { [string]: any } = if type(value) == "table" then value else {}
	local coins = if type(record.coins) == "number" then record.coins else 0
	local speedOwned = record.speedOwned == true
	local job = record.sessionJob
	local at = record.sessionAt
	local locked = type(job) == "string"
		and job ~= ""
		and type(at) == "number"
		and now - at < ProfileReader.LOCK_SECONDS
	return { coins = coins, speedOwned = speedOwned, locked = locked }
end

return ProfileReader
```

The same two functions work in a Lune script. Lune's `net.request` fetches the URL with your key in the `x-api-key` header, `serde.decode("json", response.body)` gives the entry table, and `summarize` reads it. Keep the key in an environment variable, never in the file.
