# Overtime reference

Starts from `m06-drone-wrench`.

`Types.luau`:

```lua
export type RoundPhase = "Idle" | "Active" | "Cooldown" | "Overtime"
```

`Hud.luau`, inside `parsePhase`, accept the new string before the final `return nil`. In `renderClock`, give Overtime its own objective, for example `Overtime. The drone is still out.` If you leave it out of `parsePhase`, the HUD ignores the remote and the label stays on the previous phase.

In `runRound`, pay survival at the end of Active, then wait out Overtime, then run the cooldown block you already have. Do not call `setDroneActive(false)` until Cooldown. Do not add a Config key.

```lua
awardSurvival()

local overtimeEnds = workspace:GetServerTimeNow() + activeSeconds
phase = "Overtime"
publish(phase, overtimeEnds)
waitUntil(overtimeEnds)

local cooldownSeconds = positiveOverride("TestCooldownSeconds") or Config.COOLDOWN_SECONDS
local cooldownEnds = workspace:GetServerTimeNow() + cooldownSeconds
phase = "Cooldown"
publish(phase, cooldownEnds)
tweenGates(false)
setDrillLight(false)
options.setDroneActive(false)
waitUntil(cooldownEnds)
```

Overtime reuses `activeSeconds`, the value `runRound` already computed for Active with `positiveOverride("TestRoundSeconds") or Config.ROUND_SECONDS`. Without an override, Overtime lasts `Config.ROUND_SECONDS` (40 seconds), the same as Active, as the criterion says. With `TestRoundSeconds` set to 1.5, both Active and Overtime last about 1.5 seconds. Cooldown still follows `TestCooldownSeconds`. Do not write a separate number such as `or 15` for Overtime: the test only runs with the override set, so a hard-coded fallback would pass the test and still break the criterion in a real round.

The prompt stays disabled from the start of `runRound` until Idle. The gates and the drill light stay as Active left them. The drone stays on because `setDroneActive(true)` already ran and you do not clear it yet.

Run `challenges/round-loop.luau` in Studio Play from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("round-loop", "round-overtime")`. The runner requires the test inside the server script's require cache. `requestStart` on a second copy of the module, which a plain command-bar `require` would load, is an empty function. The test sets `TestRoundSeconds` to 1.5 and `TestCooldownSeconds` to 0.6, then reads `RoundPhase`.

## The suite's round_sequence and round_idle

Overtime breaks `round_sequence` and `round_idle` in `tests/init.luau`. The suite sets `TestRoundSeconds` to 14 and `TestCooldownSeconds` to 0.6, fights the drone, then waits 20 seconds for Idle. Active plus Overtime is two copies of that 14 second override, then the 0.6 second cooldown. The wait ends while the phase is still Overtime. `cooldownSpan` stays -1. `round_idle` reports Overtime.

The old wait was long enough for Active and Cooldown. A new phase in the middle makes that deadline wrong. You lengthen the wait. You do not require the phase list to be the old three names.

In `tests/init.luau`, change the Idle wait:

```lua
	local finished = waitFor(20, function()
		return phase() == "Idle" and #seen >= 3
	end)
```

to:

```lua
	local finished = waitFor(36, function()
		return phase() == "Idle" and #seen >= 3
	end)
```

36 seconds covers a full Active, a full Overtime, and the cooldown, even if the wait started at the beginning of Active. 14 + 14 + 0.6 is 28.6. The combat block already uses part of Active before this wait, so 36 has room. `waitFor` returns as soon as the phase is Idle. Stock has no Overtime, so it still finishes in the old window and does not sit for 36 seconds.

Leave the `string.find` checks for Active, Cooldown, and Idle. They already accept an Overtime entry between Active and Cooldown. Stock never publishes Overtime, so a check that required that name would fail the suite without this chapter. The span checks stay on the Active entry and the Cooldown entry. Those lengths did not change.
