# Progression design challenge solution

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/progression_curves.luau`.

```lua
function ProgressionCurves.stepCost(tier: number, base: number, growth: number, mode: CurveMode): number
	if mode == "linear" then
		return base + growth * (tier - 1)
	end
	if mode == "poly" then
		return math.floor(base * (tier ^ growth) + 0.5)
	end
	return math.floor(base * (growth ^ (tier - 1)) + 0.5)
end

function ProgressionCurves.cumulativeThresholds(
	count: number,
	base: number,
	growth: number,
	mode: CurveMode
): { number }
	local out: { number } = {}
	local total = 0
	for tier = 1, count do
		total += ProgressionCurves.stepCost(tier, base, growth, mode)
		table.insert(out, total)
	end
	return out
end

function ProgressionCurves.minutesToUnlock(cost: number, coinsPerRound: number, roundSeconds: number): number
	local coinsPerMinute = coinsPerRound / (roundSeconds / 60)
	return cost / coinsPerMinute
end

function ProgressionCurves.checkPacing(costs: { number }, maxRatio: number): (boolean, number?)
	for index = 2, #costs do
		local prev = costs[index - 1]
		local current = costs[index]
		if prev <= 0 or current <= prev or (current / prev) > maxRatio then
			return false, index
		end
	end
	return true, nil
end

function ProgressionCurves.canPrestige(profile: ProgressionProfile, requiredTier: number): boolean
	return profile.wrenchTier >= requiredTier
end

function ProgressionCurves.applyPrestige(profile: ProgressionProfile, requiredTier: number): boolean
	if not ProgressionCurves.canPrestige(profile, requiredTier) then
		return false
	end
	profile.coins = 0
	profile.wrenchTier = 0
	profile.shieldTier = 0
	profile.prestigeCount += 1
	table.insert(profile.markers, "Rebuild_" .. tostring(profile.prestigeCount))
	return true
end
```

`cumulativeThresholds(10, 100, 50, "linear")` reproduces Module 7's exact ten-tier season table (`100, 250, 450 ... 3250`) from three parameters instead of ten hand-typed literals.

`applyPrestige` resets only soft progress (`coins`, `wrenchTier`, `shieldTier`), awards `"Rebuild_" .. tostring(profile.prestigeCount)`, and leaves `onboardingStep`, `speedPassOwned`, and `recentPurchaseIds` untouched so veterans never lose paid passes, break receipt deduplication, or replay the Day-1 tutorial.

```lua
game.ServerScriptService.RunGameTests:Invoke("progression-design", "progression-design-curves")
```

Passes: `step_linear`, `step_poly`, `step_exp`, `cumulative_matches_season_table`, `minutes_to_unlock`, `pacing_smooth_pass`, `pacing_cliff_caught`, `pacing_non_increasing_caught`, `prestige_blocked_before_cap`, `prestige_resets_soft_keeps_identity`.
