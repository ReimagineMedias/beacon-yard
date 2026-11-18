# Monetization level 3: economy arithmetic

Starts from `m06-drone-wrench`.

The check is `challenges/monetization-economy.luau`. It is not part of the default suite, spends no Robux and needs no product in Creator Hub. Edit `challenges/work/economy_math.luau`, not the test. The existing `challenges/monetization.luau` is a different check: it tests a second developer product through `MonetizationService.process`.

The test uses the numbers in `Config.luau`: `COIN_VALUE` is 5, `SURVIVAL_BONUS` is 10, Speed costs 25 and Shield costs 40. Four pickups and a survival pay 30 coins, so Speed takes one round and both items take three.

## Solution

`work/economy_math.luau`

```lua
function Economy.coinsPerRound(config: EconomyConfig, pickups: number, survived: boolean): number
	local bonus = if survived then config.SURVIVAL_BONUS else 0
	return pickups * config.COIN_VALUE + bonus
end

function Economy.roundsToAfford(price: number, income: number): number?
	if income <= 0 then
		return nil
	end
	return math.ceil(price / income)
end

function Economy.regionalFloor(defaultPrice: number): number
	return math.max(1, math.ceil(defaultPrice * 0.3))
end
```

`roundsToAfford` returns `nil` for an income of 0 or less, instead of dividing by zero and returning infinity. `regionalFloor` rounds up, so the answer is never below the 70 percent discount limit in Roblox's regional pricing rules, and the `math.max(1, ...)` keeps a tiny price at 1.

Passes: `round_survivor`, `round_downed`, `round_idle`, `round_reads_config`, `afford_speed`, `afford_both_round_up`, `afford_exact`, `afford_zero_income`, `afford_negative_income`, `floor_250`, `floor_100`, `floor_rounds_up`, `floor_at_least_one`.
