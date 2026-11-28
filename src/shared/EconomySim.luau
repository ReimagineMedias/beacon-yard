--!strict

-- Pure math for the coin economy: expected value of a drop table,
-- one day of coin income, a 30-day balance simulation and health bands.
-- Designers use it to check a balance change before it ships.
-- Only pad pickups scale with the event multiplier, like CoinService.
-- Upkeep is paid first each day, then upgrades are bought in order.
-- Healthy means coins in and coins out roughly match (a sink ratio near 1),
-- the balance stays in range, and upkeep does not eat too much of the
-- income, because a player who only repairs and shields never gets ahead.
-- This is the finished version of the economy-design challenge.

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
	-- Repairs plus shields bought: the part of spending that is upkeep.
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

		local upkeep = archetype.drills * economy.repairPerDrill + archetype.shieldsPerDay * economy.shieldPrice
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

return EconomySim
