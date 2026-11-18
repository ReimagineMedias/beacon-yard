--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Monetization: the economy arithmetic as pure functions.
--   coinsPerRound(config, pickups, survived) is the coins one round pays:
--   pickups times config.COIN_VALUE, plus config.SURVIVAL_BONUS when the
--   player survived.
--   roundsToAfford(price, income) is how many rounds of that income it
--   takes to pay a price, rounded up. An income of 0 or less never gets
--   there, so it returns nil.
--   regionalFloor(defaultPrice) is the lowest regional price Roblox allows
--   for an item: regional prices are never discounted by more than 70
--   percent, so the floor is 30 percent of the default, rounded up, and
--   never below 1.
-- Do not edit monetization-economy.luau.

export type EconomyConfig = {
	COIN_VALUE: number,
	SURVIVAL_BONUS: number,
}

local Economy = {}

function Economy.coinsPerRound(config: EconomyConfig, pickups: number, survived: boolean): number
	return 0
end

function Economy.roundsToAfford(price: number, income: number): number?
	return 0
end

function Economy.regionalFloor(defaultPrice: number): number
	return 0
end

return Economy
