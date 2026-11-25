--!strict

-- Starts from m14-ship.
-- Learner file. The rules behind a rewarded video ad for a double-coin
-- round, as pure functions with no Roblox services in them. Do not edit
-- ads.luau.
--
-- The reward is a developer product, Double Round, that the shop also
-- sells for Robux. Watching an ad to the end makes Roblox deliver a
-- receipt for it through ProcessReceipt, exactly like a purchase, except
-- that receipt.ProductPurchaseChannel is AdReward.
--
--   offer(phase, availability, doubleRounds, viewsThisSession, sessionCap)
--   says whether the "Watch an ad" button may show. It returns the first
--   reason that fails, checked in this order, or "ok":
--     "unavailable"  availability is not "IsAvailable" (the name of the
--                    Enum.AdAvailabilityResult the client got)
--     "in-round"     phase is "Active": never interrupt a drill
--     "holding"      the player already holds a double round
--     "session-cap"  viewsThisSession has reached sessionCap
--
--   grant(data, receipt, ids, coinPackCoins) applies one receipt to a
--   profile and returns what it did:
--     "unknown"      the product is neither ids.coinPack nor
--                    ids.doubleRound, or its id is 0 or less; nothing
--                    changes, and the handler answers NotProcessedYet
--     "duplicate"    receipt.PurchaseId is already in
--                    data.recentPurchaseIds; nothing changes
--     "coins"        the Coin Pack: coinPackCoins added, id recorded
--     "double-round" Double Round: data.doubleRounds goes up by 1, id
--                    recorded. A bought one is never refused, even when
--                    the player already holds one.
--   Recording an id appends it to data.recentPurchaseIds and keeps only
--   the newest RECENT_LIMIT ids (drop the oldest first).
--
--   transactionType(channel) is the economy event type for the coins a
--   receipt brings in: "RewardedAd" for the channel "AdReward", "IAP" for
--   anything else.
--
--   multiplier(boosted, eventMultiplier, maxMultiplier) is how many times
--   a coin pickup pays: eventMultiplier, doubled when boosted, never more
--   than maxMultiplier.
--
--   startRound(data) spends one held double round when a drill starts and
--   returns true, or returns false and changes nothing when none is held.

export type AdProfile = {
	coins: number,
	recentPurchaseIds: { string },
	doubleRounds: number,
}

export type AdReceipt = {
	PurchaseId: string,
	ProductId: number,
	ProductPurchaseChannel: string,
}

export type ProductIds = {
	coinPack: number,
	doubleRound: number,
}

local AdReward = {}

AdReward.RECENT_LIMIT = 50

function AdReward.offer(
	phase: string,
	availability: string,
	doubleRounds: number,
	viewsThisSession: number,
	sessionCap: number
): string
	return "ok"
end

function AdReward.grant(data: AdProfile, receipt: AdReceipt, ids: ProductIds, coinPackCoins: number): string
	return "unknown"
end

function AdReward.transactionType(channel: string): string
	return "IAP"
end

function AdReward.multiplier(boosted: boolean, eventMultiplier: number, maxMultiplier: number): number
	return eventMultiplier
end

function AdReward.startRound(data: AdProfile): boolean
	return false
end

return AdReward
