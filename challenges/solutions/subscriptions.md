# Subscriptions challenge solution

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/season_track.luau`.

```lua
function SeasonTrack.stipend(lastDay: number, now: number, subscribed: boolean, amount: number): (number, number)
	local today = math.floor(now / SeasonTrack.DAY_SECONDS)
	if not subscribed or today <= lastDay then
		return 0, lastDay
	end
	return amount, today
end

function SeasonTrack.tier(xp: number, tiers: { number }): number
	local reached = 0
	for _, threshold in tiers do
		if xp >= threshold then
			reached += 1
		end
	end
	return reached
end

function SeasonTrack.addXp(track: Track, amount: number, seasonId: string): number
	if seasonId ~= "" and track.id == seasonId then
		track.xp += amount
	end
	return track.xp
end

function SeasonTrack.claim(track: Track, tiers: { number }, index: number, premium: boolean, subscribed: boolean): string
	if index < 1 or index > SeasonTrack.tier(track.xp, tiers) then
		return "locked"
	end
	if premium and not subscribed then
		return "members-only"
	end
	local claimed = if premium then track.claimedPremium else track.claimedFree
	if table.find(claimed, index) ~= nil then
		return "claimed"
	end
	table.insert(claimed, index)
	return "ok"
end

function SeasonTrack.claimable(track: Track, tiers: { number }, subscribed: boolean): Rewards
	local rewards: Rewards = { free = {}, premium = {} }
	for index = 1, SeasonTrack.tier(track.xp, tiers) do
		if table.find(track.claimedFree, index) == nil then
			table.insert(rewards.free, index)
		end
		if subscribed and table.find(track.claimedPremium, index) == nil then
			table.insert(rewards.premium, index)
		end
	end
	return rewards
end

function SeasonTrack.rollover(track: Track, seasonId: string, tiers: { number }, subscribed: boolean): Rewards
	if track.id == seasonId then
		return { free = {}, premium = {} }
	end
	local leftovers: Rewards = if track.id == ""
		then { free = {}, premium = {} }
		else SeasonTrack.claimable(track, tiers, subscribed)
	track.id = seasonId
	track.xp = 0
	track.claimedFree = {}
	track.claimedPremium = {}
	return leftovers
end
```

`stipend` saves a day number, not a time, so "once a day" means once per UTC calendar day and a player who joins at 23:59 and again at 00:01 gets two stipends. Missed days are not paid back: the subscription's description must say "20 coins each day you play", which is what the code does. The subscription status itself is never saved. It comes from `MarketplaceService:GetUserSubscriptionStatusAsync` each session and from `Players.UserSubscriptionStatusChanged`.

`claim` checks "locked" before "members-only", so a guest who taps a premium reward they have not reached is told to keep playing, not to subscribe. `claimable` builds the premium list from XP alone, which is how a player who subscribes mid-season gets every premium tier they already reached, as Roblox's season pass design guide recommends.

`rollover` hands back the unclaimed rewards of the old season before it resets, because the same guide recommends awarding uncollected rewards at the end of a season. Premium leftovers go only to a player who is a member when the new season first loads their profile. That is a design choice: a player whose membership ended mid-season has already had the premium rewards they claimed while it was active. A track whose id is `""` comes from a profile saved before seasons existed, so it has nothing to hand back.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.subscriptions)
challenge.run(nil)
```

Or, in Play on the server: `game.ServerScriptService.RunGameTests:Invoke("subscriptions", "subscriptions-season-track")`.

Passes: `stipend_new_day`, `stipend_same_day`, `stipend_not_subscribed`, `stipend_no_back_pay`, `tier_zero`, `tier_edge`, `tier_top`, `xp_rest_week`, `claim_free`, `claim_twice`, `claim_locked`, `claim_no_tier`, `claim_members_only`, `claim_premium`, `claimable_guest`, `claimable_mid_season`, `rollover_leftovers`, `rollover_reset`, `rollover_same_season`, `rollover_first_season`.
