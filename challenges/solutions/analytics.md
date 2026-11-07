# Analytics level 3: one event when the drill returns to Idle

Starts from `m06-drone-wrench`.

The check is `challenges/analytics.luau`. It is not part of the default suite. It wraps the live `Analytics.log`, so it has to run inside the server script's require cache. A command-bar require wraps a different copy, and the round never calls that copy.

```lua
local analyticsChallenge = require(ReplicatedStorage:WaitForChild("GameTests"):WaitForChild("challenges"):WaitForChild("analytics"))
local analyticsRunner = Instance.new("BindableFunction")
analyticsRunner.Name = "RunAnalyticsChallenge"
analyticsRunner.Parent = ServerScriptService
function analyticsRunner.OnInvoke()
	analyticsChallenge.run(nil)
	return "ran"
end
```

Paste that next to `RunGameTests` in `init.server.luau`. Play, invoke it, then delete it.

## Contract

When `runRound` sets the phase back to `Idle`, call `Analytics.log` once per player. The name is `round_ended`. The value is `Config.SURVIVAL_BONUS` (10) when that player's humanoid health is above 0, and 0 otherwise. Log it once. The test fails a second call.

`round_started` stays where it is, at the start of `Active`.

## Sketch

After the idle `publish` near the end of `runRound`:

```lua
for _, player in Players:GetPlayers() do
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local value = if humanoid and humanoid.Health > 0 then Config.SURVIVAL_BONUS else 0
	Analytics.log(player, "round_ended", value)
end
```

The test shortens the round with `TestRoundSeconds` and `TestCooldownSeconds`. You do not read those attributes yourself. `RoundService` already does.
