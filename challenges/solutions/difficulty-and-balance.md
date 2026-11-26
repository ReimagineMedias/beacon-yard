# Difficulty curves and balance, level 3: TTK, wave curves and telemetry

Starts from `m14-ship`.

The check is `challenges/difficulty-and-balance.luau`. It is not part of the default suite. You edit `challenges/work/balance_curve.luau`. It checks the pure math behind Beacon Yard's combat breakpoints, sawtooth wave escalation with player-count scaling and mobile caps, and telemetry band checks.

```lua
game.ServerScriptService.RunGameTests:Invoke("difficulty-and-balance", "balance-wave-curve")
```

- `htk_beacon_yard_values`, `htk_edges`: integer hits-to-kill rounds up (`math.ceil(maxHealth / damage)`), revealing the breakpoint cliff between `WRENCH_DAMAGE = 34` (3 hits) and `33` (4 hits).
- `min_ttk_first_hit_at_zero`: the first hit lands at `t = 0`, so minimum TTK is `(hits - 1) * cooldownSeconds` (`0.8` s for 3 wrench hits at `0.4` s gap; `6.0` s for 7 drone hits at `1.0` s gap).
- `wave_1_baseline`, `wave_escalates_and_scales_players`: wave 1 solo matches Beacon Yard's baseline (1 drone at speed 12, 1 crawler), and later non-breather waves scale crawlers with player count and edge drone speed up slowly.
- `wave_3_breather`: every 3rd wave drops back to baseline drone count and speed so tension breathes in a sawtooth rhythm.
- `wave_respects_caps`: drones never exceed `MAX_DRONES` (3), crawlers never exceed `MAX_CRAWLERS` (6), and drone speed never reaches `BASE_WALK_SPEED` (`16`), keeping un-upgraded newcomers able to kite.
- `telemetry_classification`: flags a wave as `"too_hard"` when survival falls below `targetMin` or median deaths spike before 10 seconds, `"too_easy"` above `targetMax`, and `"in_band"` inside the target band.

The stock file returns zeros, static wave 1 specs and `"in_band"`. It fails 7 of the 8 checks.

## Sketch

`work/balance_curve.luau`

```lua
function Balance.hitsToKill(maxHealth: number, damage: number): number
	if maxHealth <= 0 then
		return 0
	end
	if damage <= 0 then
		return math.huge
	end
	return math.ceil(maxHealth / damage)
end

function Balance.minTtkSeconds(maxHealth: number, damage: number, cooldownSeconds: number): number
	local hits = Balance.hitsToKill(maxHealth, damage)
	if hits == math.huge then
		return math.huge
	end
	if hits <= 1 then
		return 0
	end
	return (hits - 1) * cooldownSeconds
end

function Balance.waveSpec(waveIndex: number, playerCount: number): WaveSpec
	local wave = math.max(1, math.floor(waveIndex))
	local players = math.max(1, math.floor(playerCount))
	local playerBonus = math.floor((players - 1) / 2)

	if wave % 3 == 0 then
		return {
			wave = wave,
			drones = 1,
			crawlers = math.clamp(1 + playerBonus, 1, Balance.MAX_CRAWLERS),
			droneSpeed = Balance.BASE_DRONE_SPEED,
			isBreather = true,
		}
	end

	return {
		wave = wave,
		drones = math.clamp(1 + math.floor((wave - 1) / 2), 1, Balance.MAX_DRONES),
		crawlers = math.clamp(1 + (wave - 1) + playerBonus, 1, Balance.MAX_CRAWLERS),
		droneSpeed = math.min(Balance.BASE_DRONE_SPEED + (wave - 1) * 0.5, Balance.MAX_DRONE_SPEED),
		isBreather = false,
	}
end

function Balance.classifyTelemetry(summary: TelemetrySummary, targetMin: number, targetMax: number): string
	if summary.survivalRate < targetMin then
		return "too_hard"
	end
	if summary.medianDeathSeconds ~= nil and summary.medianDeathSeconds < 10 then
		return "too_hard"
	end
	if summary.survivalRate > targetMax then
		return "too_easy"
	end
	return "in_band"
end
```

In `m16-design-pass`, `RoundService` increments a server wave counter across active drills, asks `WaveCurve.waveSpec(wave, #Players:GetPlayers())` for the spawn counts and drone speed, and logs `round_death` (with elapsed seconds) and `round_survived` through `Analytics.log` so you can retune wave caps from real telemetry.
