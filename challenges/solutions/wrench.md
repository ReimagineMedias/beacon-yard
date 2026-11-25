# Charge-up reference

Starts from `m06-drone-wrench`.

A missing charge argument stays the old swing: `WRENCH_DAMAGE` on a hit, which is 34. That keeps `wrench_kill` on the samples 100, 66, 32.

```lua
local MIN_CHARGE = 0.45
local MAX_CHARGE = 1.2
local CHARGE_BONUS = 16
local CHARGE_SLACK = 0.08

local chargeStarted: { [Player]: number } = {}

function CombatService.beginCharge(player: Player)
	chargeStarted[player] = workspace:GetServerTimeNow()
end

local function chargedAmount(charge: number): number?
	if charge ~= charge or charge == math.huge or charge == -math.huge then
		return nil
	end
	if charge < MIN_CHARGE or charge > MAX_CHARGE then
		return nil
	end
	local span = MAX_CHARGE - MIN_CHARGE
	local alpha = math.clamp((charge - MIN_CHARGE) / span, 0, 1)
	return Config.WRENCH_DAMAGE + math.floor(CHARGE_BONUS * alpha + 1e-9)
end
```

In `trySwing`, after the origin check and before the swing-gap check, read the clock once and use it for both the charge and the gap:

```lua
local now = workspace:GetServerTimeNow()
local damage = Config.WRENCH_DAMAGE
if charge ~= nil then
	if typeof(charge) ~= "number" then
		return "rejected"
	end
	local startedAt = chargeStarted[player]
	local elapsed = if startedAt ~= nil then now - startedAt else -1
	local amount = chargedAmount(charge)
	if amount == nil or startedAt == nil or charge > elapsed + CHARGE_SLACK then
		return "rejected"
	end
	damage = amount
end
```

Delete the later `local now` so you do not declare it twice. A reject here returns before `lastSwing[player] = now`. After an accepted swing, set `chargeStarted[player] = nil`. On a hit, call `DroneService.damageFromWrench(damage)` instead of always passing `Config.WRENCH_DAMAGE`.

0.45 seconds deals 34. 1.2 seconds deals 50. A charge of 2 is rejected even if the player really waited. A charge of 1.0 after only 0.12 seconds is rejected because the server clock does not support it.

Remote, so a client claim still hits the same function:

```lua
Remotes.get("Swing").OnServerEvent:Connect(function(player: Player, origin: unknown, direction: unknown, charge: unknown)
	local claimed = if typeof(charge) == "number" then charge else nil
	CombatService.trySwing(player, origin, direction, claimed)
end)
```

The client should call a new remote, or the same remote with no charge, on button down so the server can run `beginCharge`. The test does not need that remote. It calls `beginCharge` and `trySwing` on the module.

Run `challenges/wrench.luau` during a Play with a character, from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("wrench", "wrench-charge")`. It expects:

- charge 2, after a real 1.25 second hold, returns `rejected` and does not change health
- charge 1, after 0.12 seconds, returns `rejected`
- a nil charge hits for 34
- charge 1.2, after a 1.15 second hold and after the 0.4 second gap, hits for 50
