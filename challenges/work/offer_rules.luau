--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. The rules behind one contextual offer from the
-- monetization-design lesson: after a drill the player nearly lost, offer
-- the Shield for coins, or the Coin Pack for Robux, but only when it is
-- fair to ask. Pure functions with no Roblox services in them. Do not edit
-- monetization-design.luau.
--
--   nearMiss(result) is true when the player was downed during the drill,
--   or survived with endHealth above 0 and at most NEAR_MISS_HEALTH (one
--   drone hit).
--
--   decide(state, result) returns two strings: what to offer ("none",
--   "shield" or "coin-pack") and why ("ok" or the first rule that failed).
--   Check the rules in this order:
--     "in-drill"       state.phase is "Active": never interrupt a drill
--     "not-cooldown"   state.phase is anything else but "Cooldown"
--     "no-near-miss"   nearMiss(result) is false
--     "session-cap"    offersThisSession has reached MAX_PER_SESSION
--     "cooldown"       the last offer was under COOLDOWN_SECONDS ago
--     "just-bought"    the last purchase was under COOLDOWN_SECONDS ago
--     "shielded"       the player already holds a Shield charge
--   Then: "shield", "ok" when coins >= SHIELD_PRICE (the offer costs no
--   Robux); "none", "too-new" when drillsPlayed < MIN_DRILLS_FOR_ROBUX;
--   otherwise "coin-pack", "ok".
--
--   copy(kind, price) is the sentence on the offer banner. For "shield"
--   and "coin-pack" it must mention the price (as digits), be at most
--   MAX_COPY_LENGTH characters, and contain none of PRESSURE_WORDS as a
--   whole word, in any letter case: "now" fails, "know" and "snow" pass,
--   and "!" counts anywhere. For "none" it returns "".

local Offer = {}

Offer.NEAR_MISS_HEALTH = 15
Offer.MAX_PER_SESSION = 2
Offer.COOLDOWN_SECONDS = 600
Offer.MIN_DRILLS_FOR_ROBUX = 3
Offer.SHIELD_PRICE = 40
Offer.MAX_COPY_LENGTH = 48
Offer.PRESSURE_WORDS = { "now", "last chance", "hurry", "only", "limited", "!" }

export type DrillResult = { downed: boolean, endHealth: number }

export type OfferState = {
	phase: string,
	coins: number,
	shieldCharges: number,
	drillsPlayed: number,
	offersThisSession: number,
	lastOfferAt: number?,
	lastPurchaseAt: number?,
	now: number,
}

function Offer.nearMiss(result: DrillResult): boolean
	return result.downed
end

function Offer.decide(state: OfferState, result: DrillResult): (string, string)
	return "coin-pack", "ok"
end

function Offer.copy(kind: string, price: number): string
	return "LAST CHANCE! Buy it now!"
end

return Offer
