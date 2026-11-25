--!strict

-- Starts from m14-ship.
-- Level 3 check for the ads lesson: the rewarded video rules in
-- work/ad_reward.luau, with no AdService call and no real ad. Not part of
-- the default suite.

type AdProfile = {
	coins: number,
	recentPurchaseIds: { string },
	doubleRounds: number,
}

type AdReceipt = {
	PurchaseId: string,
	ProductId: number,
	ProductPurchaseChannel: string,
}

type ProductIds = {
	coinPack: number,
	doubleRound: number,
}

local AdReward = require(script.Parent:WaitForChild("work"):WaitForChild("ad_reward")) :: {
	RECENT_LIMIT: number,
	offer: (
		phase: string,
		availability: string,
		doubleRounds: number,
		viewsThisSession: number,
		sessionCap: number
	) -> string,
	grant: (data: AdProfile, receipt: AdReceipt, ids: ProductIds, coinPackCoins: number) -> string,
	transactionType: (channel: string) -> string,
	multiplier: (boosted: boolean, eventMultiplier: number, maxMultiplier: number) -> number,
	startRound: (data: AdProfile) -> boolean,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

-- Made-up product ids; the test never talks to Roblox.
local IDS: ProductIds = { coinPack = 1001, doubleRound = 1002 }
local COIN_PACK_COINS = 50

local function profile(): AdProfile
	return { coins = 0, recentPurchaseIds = {}, doubleRounds = 0 }
end

local function receipt(purchaseId: string, productId: number, channel: string): AdReceipt
	return { PurchaseId = purchaseId, ProductId = productId, ProductPurchaseChannel = channel }
end

return {
	name = "ads",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		-- offer: the button shows only when every rule allows it.
		local okOffer = AdReward.offer("Idle", "IsAvailable", 0, 0, 3)
		expect(ctx, "offer_ok", okOffer == "ok", "an available ad between drills shows, got " .. tostring(okOffer))
		local noFill = AdReward.offer("Idle", "NoFill", 0, 0, 3)
		expect(ctx, "offer_no_fill", noFill == "unavailable", "NoFill hides the button, got " .. tostring(noFill))
		local inRound = AdReward.offer("Active", "IsAvailable", 0, 0, 3)
		expect(ctx, "offer_in_round", inRound == "in-round", "never during a drill, got " .. tostring(inRound))
		local cooldown = AdReward.offer("Cooldown", "IsAvailable", 0, 0, 3)
		expect(ctx, "offer_cooldown", cooldown == "ok", "the cooldown is a safe moment, got " .. tostring(cooldown))
		local holding = AdReward.offer("Idle", "IsAvailable", 1, 0, 3)
		expect(ctx, "offer_holding", holding == "holding", "one double round at a time, got " .. tostring(holding))
		local capped = AdReward.offer("Idle", "IsAvailable", 0, 3, 3)
		expect(ctx, "offer_cap", capped == "session-cap", "three views is the cap, got " .. tostring(capped))
		local first = AdReward.offer("Active", "PlayerIneligible", 1, 3, 3)
		expect(ctx, "offer_order", first == "unavailable", "availability is checked first, got " .. tostring(first))

		-- grant: the ad reward and the Coin Pack share one receipt handler.
		local data = profile()
		local adGrant = AdReward.grant(data, receipt("ad-1", IDS.doubleRound, "AdReward"), IDS, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_double_round",
			adGrant == "double-round" and data.doubleRounds == 1 and data.coins == 0,
			"an ad receipt adds one double round and no coins, got "
				.. tostring(adGrant)
				.. ", "
				.. tostring(data.doubleRounds)
				.. " rounds, "
				.. tostring(data.coins)
				.. " coins"
		)
		local again = AdReward.grant(data, receipt("ad-1", IDS.doubleRound, "AdReward"), IDS, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_duplicate",
			again == "duplicate" and data.doubleRounds == 1 and #data.recentPurchaseIds == 1,
			"the same purchase id grants once, got " .. tostring(again) .. " and " .. tostring(data.doubleRounds)
		)
		local bought = AdReward.grant(data, receipt("buy-1", IDS.doubleRound, "InExperience"), IDS, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_bought_stacks",
			bought == "double-round" and data.doubleRounds == 2,
			"a bought double round is never refused, got " .. tostring(bought) .. " and " .. tostring(data.doubleRounds)
		)
		local pack = AdReward.grant(data, receipt("buy-2", IDS.coinPack, "InExperience"), IDS, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_coin_pack",
			pack == "coins" and data.coins == 50 and data.doubleRounds == 2,
			"the Coin Pack still pays 50 coins, got " .. tostring(pack) .. " and " .. tostring(data.coins)
		)
		local before = #data.recentPurchaseIds
		local stranger = AdReward.grant(data, receipt("x-1", 999, "InExperience"), IDS, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_unknown",
			stranger == "unknown" and #data.recentPurchaseIds == before and data.coins == 50,
			"an unknown product changes nothing, got " .. tostring(stranger)
		)
		local off = profile()
		local zero =
			AdReward.grant(off, receipt("z-1", 0, "AdReward"), { coinPack = 0, doubleRound = 0 }, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_id_zero",
			zero == "unknown" and off.doubleRounds == 0 and #off.recentPurchaseIds == 0,
			"a product id of 0 is switched off, got " .. tostring(zero)
		)

		local full = profile()
		for i = 1, AdReward.RECENT_LIMIT do
			table.insert(full.recentPurchaseIds, "old-" .. i)
		end
		AdReward.grant(full, receipt("new-1", IDS.doubleRound, "AdReward"), IDS, COIN_PACK_COINS)
		expect(
			ctx,
			"grant_keeps_recent",
			#full.recentPurchaseIds == AdReward.RECENT_LIMIT
				and full.recentPurchaseIds[1] == "old-2"
				and full.recentPurchaseIds[AdReward.RECENT_LIMIT] == "new-1",
			"the list keeps the newest " .. AdReward.RECENT_LIMIT .. " ids, oldest dropped first"
		)

		-- transactionType: ad coins are their own source on the Economy page.
		expect(
			ctx,
			"type_ad",
			AdReward.transactionType("AdReward") == "RewardedAd",
			"an ad receipt is a RewardedAd source"
		)
		expect(ctx, "type_bought", AdReward.transactionType("InExperience") == "IAP", "a purchase is IAP")

		-- multiplier: the boost stacks with Scrap Rush but never passes the cap.
		expect(ctx, "mult_plain", AdReward.multiplier(false, 1, 5) == 1, "no boost and no event pays 1x")
		expect(ctx, "mult_boost", AdReward.multiplier(true, 1, 5) == 2, "a double round pays 2x")
		expect(ctx, "mult_event", AdReward.multiplier(true, 2, 5) == 4, "a double round in Scrap Rush x2 pays 4x")
		local capMult = AdReward.multiplier(true, 3, 5)
		expect(ctx, "mult_cap", capMult == 5, "EVENT_MAX_MULTIPLIER caps it at 5, got " .. tostring(capMult))

		-- startRound: one held round is spent per drill.
		local holder = profile()
		holder.doubleRounds = 1
		local spent = AdReward.startRound(holder)
		local spentAgain = AdReward.startRound(holder)
		expect(
			ctx,
			"start_round",
			spent == true and spentAgain == false and holder.doubleRounds == 0,
			"one double round boosts one drill, then none is left"
		)
	end,
}
