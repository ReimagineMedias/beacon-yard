# Economy design challenge solution

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/economy_sim.luau`.

```lua
function EconomySim.expectedValue(outcomes: { Outcome }): number
	local total = 0
	for _, outcome in outcomes do
		total += outcome.chance * outcome.value
	end
	return total
end

function EconomySim.dailySource(archetype: Archetype, rates: Rates): number
	local perDrill = archetype.padsPerDrill * rates.coinValue * rates.eventMultiplier
		+ rates.survivalBonus
		+ archetype.crawlersPerDrill * rates.crawlerBounty
	return archetype.drills * perDrill
end

function EconomySim.simulateDays(archetype: Archetype, economy: EconomyConfig, days: number): SimResult
	local balance = 0
	local totalEarned = 0
	local totalSpent = 0
	local upkeepSpent = 0
	local nextUpgrade = 1
	local upgradesBought = 0

	for _ = 1, days do
		local earned = EconomySim.dailySource(archetype, economy.rates)
		balance += earned
		totalEarned += earned

		local upkeep = archetype.drills * economy.repairPerDrill
			+ archetype.shieldsPerDay * economy.shieldPrice
		local paidUpkeep = math.min(balance, upkeep)
		balance -= paidUpkeep
		totalSpent += paidUpkeep
		upkeepSpent += paidUpkeep

		while nextUpgrade <= #economy.upgrades and balance >= economy.upgrades[nextUpgrade] do
			local cost = economy.upgrades[nextUpgrade]
			balance -= cost
			totalSpent += cost
			upgradesBought += 1
			nextUpgrade += 1
		end
	end

	local sinkRatio = if totalEarned > 0 then totalSpent / totalEarned else 0
	return {
		totalEarned = totalEarned,
		totalSpent = totalSpent,
		balance = balance,
		upgradesBought = upgradesBought,
		sinkRatio = sinkRatio,
		upkeepSpent = upkeepSpent,
	}
end

function EconomySim.inTargetBands(result: SimResult, bands: TargetBands): (boolean, string)
	if result.sinkRatio < bands.minSinkRatio then
		return false, "inflation"
	end
	if result.balance > bands.maxBalance then
		return false, "balance-high"
	end
	if result.totalEarned > 0 and result.upkeepSpent / result.totalEarned > bands.maxUpkeepShare then
		return false, "starved"
	end
	if result.balance < bands.minBalance then
		return false, "balance-low"
	end
	return true, "ok"
end
```

`dailySource` multiplies only pad pickups by `eventMultiplier`, matching how `CoinService.luau` applies `FlagService.coinMultiplier()` while `RoundService` and `CrawlerService` pay flat bonuses.

`simulateDays` runs day by day so upkeep sinks are paid continuously while finite upgrades are consumed in order. Checking `inTargetBands` in CI catches inflation or starvation before a balance update reaches live servers.

A sink ratio near 1 is healthy: Roblox's economy guidance is that sources minus sinks should stay close to zero. So the bands have a minimum sink ratio (below it the economy inflates) but no maximum. "Starved" is about upkeep instead: when repairs and shields take more than `maxUpkeepShare` of everything earned, the player never gets ahead.

```lua
game.ServerScriptService.RunGameTests:Invoke("economy-design", "economy-design-sim")
```

Passes: `ev_baseline`, `ev_event_drop`, `daily_source_normal`, `daily_source_rush_pads_only`, `sim_totals`, `sim_sink_ratio`, `bands_healthy`, `bands_inflation`, `bands_starved`, `bands_high_sink_ok`, `bands_balance_high`.
