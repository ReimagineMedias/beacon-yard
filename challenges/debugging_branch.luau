--!strict

-- Starts from m04-two-sides.
-- Learner file for the debugging Level 3 challenge.
-- challenges/debugging.luau calls payout. Do not edit that test.
-- Symptom: distance 1 pays 0, distance 20 pays 10. Coin value is 5.
-- The real CoinService pays the coin value at 12 studs or closer, and 0 past that.
-- Set a server breakpoint on the comparison. Watch distance. Fix this function.

local Branch = {}

function Branch.payout(distance: number, coinValue: number): number
	if distance > 12 then
		return coinValue * 2
	end
	return 0
end

return Branch
