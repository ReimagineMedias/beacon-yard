# Live ops migration chain solution

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/work/live_ops_migration.luau`. A profile carries a `version`; no version means 1. Each step moves a record up by exactly one version, so a v1 record passes through v2 on its way to v3. Skipping a step, or running them in the wrong order, loses data: the v3 step reads `speedOwned`, which only the v2 step creates.

```lua
local CURRENT = 3

local steps: { [number]: (Profile) -> Profile } = {
	[1] = function(profile)
		if profile.speedOwned == nil then
			profile.speedOwned = false
		end
		return profile
	end,
	[2] = function(profile)
		if profile.passes == nil then
			profile.passes = { speed = profile.speedOwned == true }
		end
		profile.speedOwned = nil
		return profile
	end,
}

function Migration.upgrade(profile: Profile): Profile
	local out: Profile = {}
	for key, value in profile do
		out[key] = value
	end
	local version = if typeof(out.version) == "number" then out.version :: number else 1
	while version < CURRENT do
		out = steps[version](out)
		version += 1
		out.version = version
	end
	return out
end
```

The copy at the top keeps the caller's table untouched and every field the chain does not know about. The loop stops at `CURRENT`, so a record that is already v3, or a v4 written by a newer server, is returned as it is and never downgraded. Each step also checks whether its result is already there, which makes a half-migrated record safe to run again. Because a profile may be loaded by an old server and a new one on the same day, the steps only add or move fields and never delete data the chain does not own.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["live-ops-migration"])
challenge.run(nil)
```

Passes: `v1_reaches_v3`, `order_matters`, `explicit_v1`, `unknown_fields_kept`, `idempotent`, `v3_untouched`, `future_not_downgraded`, `input_untouched`.
