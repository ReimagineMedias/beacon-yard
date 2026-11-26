# Monetization design level 3: a near-miss offer with limits

Starts from `m14-ship`.

The check is `challenges/monetization-design.luau`. It is not part of the default suite, opens no purchase prompt and spends no Robux. Edit `challenges/work/offer_rules.luau`, not the test.

The rules: offer only in Cooldown, never during a drill, and only after a near miss (downed, or alive with 15 health or less). At most 2 offers a session, none within 600 seconds of the last offer or the last purchase, none to a player who already holds a Shield. A player who can afford the Shield is offered the Shield for coins; a Robux offer waits until the player has played 3 drills. The banner names the price and uses no pressure words.

## Solution

`work/offer_rules.luau`

```lua
function Offer.nearMiss(result: DrillResult): boolean
	if result.downed then
		return true
	end
	return result.endHealth > 0 and result.endHealth <= Offer.NEAR_MISS_HEALTH
end

local function within(at: number?, now: number): boolean
	return at ~= nil and now - at < Offer.COOLDOWN_SECONDS
end

function Offer.decide(state: OfferState, result: DrillResult): (string, string)
	if state.phase == "Active" then
		return "none", "in-drill"
	end
	if state.phase ~= "Cooldown" then
		return "none", "not-cooldown"
	end
	if not Offer.nearMiss(result) then
		return "none", "no-near-miss"
	end
	if state.offersThisSession >= Offer.MAX_PER_SESSION then
		return "none", "session-cap"
	end
	if within(state.lastOfferAt, state.now) then
		return "none", "cooldown"
	end
	if within(state.lastPurchaseAt, state.now) then
		return "none", "just-bought"
	end
	if state.shieldCharges >= 1 then
		return "none", "shielded"
	end
	if state.coins >= Offer.SHIELD_PRICE then
		return "shield", "ok"
	end
	if state.drillsPlayed < Offer.MIN_DRILLS_FOR_ROBUX then
		return "none", "too-new"
	end
	return "coin-pack", "ok"
end

function Offer.copy(kind: string, price: number): string
	if kind == "shield" then
		return string.format("Shield for the next drill: %d coins", price)
	elseif kind == "coin-pack" then
		return string.format("Coin Pack, 50 coins: %d Robux", price)
	end
	return ""
end

```

The order of the checks is the design. The drill check comes first, so nothing a player has done can make an offer appear mid-fight. The caps and cooldowns come before the choice of product, so a player who said no twice is left alone whatever their balance. The Shield for coins comes before the Coin Pack, so the offer solves the player's problem with what they already have before it asks for money. Any wording works for `copy` as long as it names the price, fits in 48 characters and avoids the pressure words; "Shield for the next drill: 40 coins" is one.

Passes: `pressure_whole_word`, `pressure_inside_words`, `near_miss_downed`, `near_miss_one_hit`, `near_miss_safe`, `near_miss_zero_alive`, `never_mid_drill`, `only_in_cooldown`, `no_offer_after_easy_drill`, `session_cap`, `offer_cooldown`, `just_bought`, `already_shielded`, `shield_for_coins_first`, `no_robux_for_newcomers`, `coin_pack_last`, `cooldowns_expire`, `copy_none_empty`, `copy_shield_price`, `copy_shield_length`, `copy_shield_calm`, `copy_coin-pack_price`, `copy_coin-pack_length`, `copy_coin-pack_calm`.
