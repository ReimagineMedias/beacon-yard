--!strict

-- Coins a player bought with Robux are never destroyed. The profile keeps
-- two numbers: coins (the whole balance) and boughtCoins (the part of it
-- that came from the Coin Pack). The rest, coins - boughtCoins, is earned.
-- Spending uses earned coins first, so a Rebuild, which resets earned
-- coins, never takes away something the player paid real money for.
-- These are plain functions with no services, so DataService and
-- UpgradeService share one rule and a spec can check it.

local CoinSplit = {}

-- Keeps 0 <= bought <= coins. Returns the fixed bought amount.
function CoinSplit.clamp(coins: number, bought: number): number
	return math.max(0, math.min(bought, coins))
end

-- The earned part of a balance.
function CoinSplit.earned(coins: number, bought: number): number
	return coins - CoinSplit.clamp(coins, bought)
end

-- Spends `amount`, earned coins first. Returns the new coins and bought
-- amounts, or nil when the balance is too small or the amount is not
-- positive.
function CoinSplit.spend(coins: number, bought: number, amount: number): (number?, number?)
	if amount <= 0 or coins < amount then
		return nil, nil
	end
	local keptBought = CoinSplit.clamp(coins, bought)
	local earned = coins - keptBought
	local left = coins - amount
	if amount > earned then
		keptBought -= amount - earned
	end
	return left, CoinSplit.clamp(left, keptBought)
end

-- A Rebuild: earned coins reset to 0, bought coins stay.
function CoinSplit.rebuild(coins: number, bought: number): (number, number)
	local kept = CoinSplit.clamp(coins, bought)
	return kept, kept
end

return CoinSplit
