# Ads challenge solution

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/ad_reward.luau`.

```lua
function AdReward.offer(
	phase: string,
	availability: string,
	doubleRounds: number,
	viewsThisSession: number,
	sessionCap: number
): string
	if availability ~= "IsAvailable" then
		return "unavailable"
	end
	if phase == "Active" then
		return "in-round"
	end
	if doubleRounds > 0 then
		return "holding"
	end
	if viewsThisSession >= sessionCap then
		return "session-cap"
	end
	return "ok"
end

local function record(data: AdProfile, purchaseId: string)
	table.insert(data.recentPurchaseIds, purchaseId)
	while #data.recentPurchaseIds > AdReward.RECENT_LIMIT do
		table.remove(data.recentPurchaseIds, 1)
	end
end

function AdReward.grant(data: AdProfile, receipt: AdReceipt, ids: ProductIds, coinPackCoins: number): string
	local productId = receipt.ProductId
	local isPack = ids.coinPack > 0 and productId == ids.coinPack
	local isRound = ids.doubleRound > 0 and productId == ids.doubleRound
	if not isPack and not isRound then
		return "unknown"
	end
	if table.find(data.recentPurchaseIds, receipt.PurchaseId) ~= nil then
		return "duplicate"
	end
	record(data, receipt.PurchaseId)
	if isPack then
		data.coins += coinPackCoins
		return "coins"
	end
	data.doubleRounds += 1
	return "double-round"
end

function AdReward.transactionType(channel: string): string
	if channel == "AdReward" then
		return "RewardedAd"
	end
	return "IAP"
end

function AdReward.multiplier(boosted: boolean, eventMultiplier: number, maxMultiplier: number): number
	local value = if boosted then eventMultiplier * 2 else eventMultiplier
	return math.min(value, maxMultiplier)
end

function AdReward.startRound(data: AdProfile): boolean
	if data.doubleRounds <= 0 then
		return false
	end
	data.doubleRounds -= 1
	return true
end
```

`offer` checks availability first because only the client can ask `AdService:GetAdAvailabilityNowAsync`, and the button should never show for an ad that is not there. The drill check comes next: Roblox's rewarded video page asks you not to harm a player's character while an ad plays, and an ad in the middle of a 40-second chase would do exactly that. Idle and Cooldown are safe. The session cap of 3 follows the rewarded video playbook's advice of at least two or three prompts per session.

`grant` is the same check, grant and record order as `ReceiptRules.applyReceipt`, with one difference: it looks at the product id first. An id it does not know returns `"unknown"` and the handler answers `NotProcessedYet`, so a product added in Creator Hub before the code knows about it is delivered again later instead of being lost. An id of 0 never matches, so a product that is switched off cannot be granted. A double round that the player bought is granted even when they already hold one: only the ad button has the one-at-a-time rule, because a paid grant must never be refused.

`transactionType` returns a custom type name. Roblox's economy events accept your own transaction type names as well as the built-in ones, and there is no built-in type for ads, so `RewardedAd` gives ad coins their own row on the Economy page.

`multiplier` doubles whatever Scrap Rush pays and then applies the same cap `FlagService` uses, `Config.EVENT_MAX_MULTIPLIER` (5), so a boost during a big event cannot run away.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.ads)
challenge.run(nil)
```

Or, in Play on the server: `game.ServerScriptService.RunGameTests:Invoke("ads", "ads-reward-rules")`.

Passes: `offer_ok`, `offer_no_fill`, `offer_in_round`, `offer_cooldown`, `offer_holding`, `offer_cap`, `offer_order`, `grant_double_round`, `grant_duplicate`, `grant_bought_stacks`, `grant_coin_pack`, `grant_unknown`, `grant_id_zero`, `grant_keeps_recent`, `type_ad`, `type_bought`, `mult_plain`, `mult_boost`, `mult_event`, `mult_cap`, `start_round`.
