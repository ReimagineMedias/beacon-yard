# Capstone part 1 solutions: yard extensions on m14-ship

Starts from `m14-ship` (your own completed Beacon Yard repository).

Both challenges talk to live server services (`CombatService`, `DataService`, `DataMigration`), so run them with the Course Runner, which requires the test inside the server script's `require` cache. In Studio's server command bar during Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("capstone_swarm", "capstone-swarm")
```

For Project 2 use `Invoke("capstone_daily_profile", "capstone-daily-profile")`.

---

## Project 1: Swarm drone (`capstone_swarm`)

### 1. `src/shared/Config.luau`

Add the Swarm's health constant next to `DRONE_MAX_HEALTH` without changing `WRENCH_DAMAGE` (34) or `DRONE_MAX_HEALTH` (100):

```lua
SWARM_MAX_HEALTH = 50,
```

### 2. `src/server/CombatService.luau`

Add the `"Swarm"` tag constant alongside `DRONE_TAG` and `CRAWLER_TAG`:

```lua
local DRONE_TAG = "Drone"
local CRAWLER_TAG = "Crawler"
local SWARM_TAG = "Swarm"
```

Recognize `SWARM_TAG` in `targetTag`:

```lua
local function targetTag(instance: Instance): string?
	local current: Instance? = instance
	while current do
		if CollectionService:HasTag(current, DRONE_TAG) then
			return DRONE_TAG
		end
		if CollectionService:HasTag(current, CRAWLER_TAG) then
			return CRAWLER_TAG
		end
		if CollectionService:HasTag(current, SWARM_TAG) then
			return SWARM_TAG
		end
		current = current.Parent
	end
	return nil
end
```

Include `"Swarm"` parts in the raycast include list inside `CombatService.trySwing`:

```lua
local targets = CollectionService:GetTagged(DRONE_TAG)
for _, crawler in CollectionService:GetTagged(CRAWLER_TAG) do
	table.insert(targets, crawler)
end
for _, swarm in CollectionService:GetTagged(SWARM_TAG) do
	table.insert(targets, swarm)
end
params.FilterDescendantsInstances = targets
```

Handle a `"Swarm"` hit after `feedback(player, "hit", nil)`:

```lua
if tag == SWARM_TAG then
	local targetRoot = result.Instance
	local health = targetRoot:GetAttribute("Health")
	if typeof(health) == "number" then
		local remaining = health - Config.WRENCH_DAMAGE
		targetRoot:SetAttribute("Health", remaining)
		if remaining <= 0 then
			local model = targetRoot:FindFirstAncestorOfClass("Model")
			if model ~= nil then
				model:Destroy()
			else
				targetRoot:Destroy()
			end
		end
	end
	return "hit"
end
```

Expected Output:

- `TEST PASS swarm_config`
- `TEST PASS swarm_ignores_untagged`
- `TEST PASS swarm_first_hit`
- `TEST PASS swarm_destroyed`

---

## Project 2: ProfileStore daily grant (`capstone_daily_profile`)

### 1. `src/shared/Config.luau`

Add the reward amount and interval in seconds:

```lua
DAILY_COINS = 25,
DAILY_INTERVAL_SECONDS = 86400,
```

### 2. `src/server/DataMigration.luau`

Add `lastDaily: number` to `export type ProfileData` and default it to `0` inside `DataMigration.template()`:

```lua
export type ProfileData = {
	coins: number,
	speedOwned: boolean,
	legacyImported: boolean,
	onboardingStep: number,
	lastDaily: number,
}

function DataMigration.template(): ProfileData
	return {
		coins = 0,
		speedOwned = false,
		legacyImported = false,
		onboardingStep = 0,
		lastDaily = 0,
	}
end
```

Because `DataService` passes `DataMigration.template()` to `ProfileStore.New` and calls `session:Reconcile()` on join, every existing player automatically gets `lastDaily = 0` on their next session.

### 3. `src/server/DataService.luau`

Add `DataService.claimDaily` so ProfileStore's live session owns the mutation and autosaves it:

```lua
function DataService.claimDaily(player: Player, now: number?): number
	local data = waitProfile(player)
	if not data then
		return 0
	end
	local currentTime = if now ~= nil then now else os.time()
	if data.lastDaily ~= 0 and currentTime - data.lastDaily < Config.DAILY_INTERVAL_SECONDS then
		return 0
	end
	data.lastDaily = currentTime
	data.coins += Config.DAILY_COINS
	pushCoins(player)
	return Config.DAILY_COINS
end
```

Expected Output:

- `TEST PASS daily_config`
- `TEST PASS daily_template`
- `TEST PASS daily_reconcile`
- `TEST PASS daily_first_claim`
- `TEST PASS daily_cooldown_blocks`
- `TEST PASS daily_next_day_pays`
