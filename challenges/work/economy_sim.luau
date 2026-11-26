--!strict

-- Starts from m14-ship.
-- Learner file. Pure-Luau 30-day virtual economy simulator and health
-- band checker, with no Roblox services. Do not edit economy-design.luau.
--
--   expectedValue(outcomes) computes the sum of (o.chance * o.value)
--   across every entry in outcomes.
--
--   dailySource(archetype, rates) computes one day of coin earnings:
--     drills * (padsPerDrill * coinValue * eventMultiplier
--               + survivalBonus
--               + crawlersPerDrill * crawlerBounty)
--   Only pad pickups multiply by eventMultiplier (matching CoinService).
--
--   simulateDays(archetype, economy, days) starts at balance 0 and steps
--   from day 1 to days. Each day:
--     1. Add dailySource(archetype, economy.rates) to balance and totalEarned.
--     2. Compute dailyUpkeep = archetype.drills * economy.repairPerDrill
--        + archetype.shieldsPerDay * economy.shieldPrice.
--        Spend paid = math.min(balance, dailyUpkeep), updating balance and totalSpent.
--     3. While the next unbought upgrade in economy.upgrades is affordable
--        (balance >= cost), buy it, updating balance, totalSpent and upgradesBought.
--   Also add each upkeep payment (step 2) to upkeepSpent.
--   Return { totalEarned, totalSpent, balance, upgradesBought, sinkRatio,
--   upkeepSpent } where sinkRatio is totalSpent / totalEarned (or 0 when
--   totalEarned <= 0).
--
--   inTargetBands(result, bands) returns (ok, reason), checking in order:
--     - result.sinkRatio < bands.minSinkRatio   -> false, "inflation"
--     - result.balance > bands.maxBalance       -> false, "balance-high"
--     - upkeepSpent / totalEarned > bands.maxUpkeepShare
--                                               -> false, "starved"
--     - result.balance < bands.minBalance       -> false, "balance-low"
--     - otherwise                               -> true, "ok"
--   A sink ratio near 1 is healthy (sources minus sinks close to zero), so
--   there is no maximum sink ratio. "starved" means upkeep eats too much
--   of the income. Guard the division when totalEarned is 0.

export type Outcome = {
	name: string,
	chance: number,
	value: number,
}

export type Archetype = {
	drills: number,
	padsPerDrill: number,
	crawlersPerDrill: number,
	shieldsPerDay: number,
}

export type Rates = {
	coinValue: number,
	survivalBonus: number,
	crawlerBounty: number,
	eventMultiplier: number,
}

export type EconomyConfig = {
	rates: Rates,
	repairPerDrill: number,
	shieldPrice: number,
	upgrades: { number },
}

export type SimResult = {
	totalEarned: number,
	totalSpent: number,
	balance: number,
	upgradesBought: number,
	sinkRatio: number,
	upkeepSpent: number,
}

export type TargetBands = {
	minBalance: number,
	maxBalance: number,
	minSinkRatio: number,
	maxUpkeepShare: number,
}

local EconomySim = {}

function EconomySim.expectedValue(outcomes: { Outcome }): number
	return 0
end

function EconomySim.dailySource(archetype: Archetype, rates: Rates): number
	return 0
end

function EconomySim.simulateDays(archetype: Archetype, economy: EconomyConfig, days: number): SimResult
	return {
		totalEarned = 0,
		totalSpent = 0,
		balance = 0,
		upgradesBought = 0,
		sinkRatio = 0,
		upkeepSpent = 0,
	}
end

function EconomySim.inTargetBands(result: SimResult, bands: TargetBands): (boolean, string)
	return false, "unimplemented"
end

return EconomySim
