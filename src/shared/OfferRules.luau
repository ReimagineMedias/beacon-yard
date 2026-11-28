--!strict

-- The rules behind one contextual offer after a drill the player nearly lost.
-- It offers the Shield for coins, or the Coin Pack for Robux, only when fair.
-- It never offers during a drill, and it caps offers per session.
-- Cooldowns apply after an offer and after a purchase.
-- The banner copy names the price and uses no pressure words.
-- This is the finished version of the monetization-design challenge. The
-- Shield price and the Coin Pack's coins come from the data folder
-- (items.json, rewards.json), the same numbers the shop uses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Content = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Content"))

local Offer = {}

Offer.NEAR_MISS_HEALTH = 15
Offer.MAX_PER_SESSION = 2
Offer.COOLDOWN_SECONDS = 600
Offer.MIN_DRILLS_FOR_ROBUX = 3
Offer.SHIELD_PRICE = Content.price("Shield")
Offer.COIN_PACK_COINS = Content.reward("CoinPack").coins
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
		return string.format("Coin Pack, %d coins: %d Robux", Offer.COIN_PACK_COINS, price)
	end
	return ""
end

return Offer
