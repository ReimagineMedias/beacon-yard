--!strict

-- Starts from m14-ship.
-- Level 3 check for the subscriptions lesson: the Yard Crew stipend and
-- the Scrap Rush season track in work/season_track.luau, with no
-- MarketplaceService call and no real subscription. Not part of the
-- default suite.

type Track = {
	id: string,
	xp: number,
	claimedFree: { number },
	claimedPremium: { number },
}

type Rewards = {
	free: { number },
	premium: { number },
}

local SeasonTrack = require(script.Parent:WaitForChild("work"):WaitForChild("season_track")) :: {
	DAY_SECONDS: number,
	stipend: (lastDay: number, now: number, subscribed: boolean, amount: number) -> (number, number),
	tier: (xp: number, tiers: { number }) -> number,
	addXp: (track: Track, amount: number, seasonId: string) -> number,
	claim: (track: Track, tiers: { number }, index: number, premium: boolean, subscribed: boolean) -> string,
	claimable: (track: Track, tiers: { number }, subscribed: boolean) -> Rewards,
	rollover: (track: Track, seasonId: string, tiers: { number }, subscribed: boolean) -> Rewards,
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

local function same(list: { number }, wanted: { number }): boolean
	if #list ~= #wanted then
		return false
	end
	for i, value in wanted do
		if list[i] ~= value then
			return false
		end
	end
	return true
end

local function show(list: { number }): string
	local parts = {}
	for _, value in list do
		table.insert(parts, tostring(value))
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

-- Ten tiers, the starting point Roblox's season pass guide suggests.
local TIERS = { 100, 250, 450, 700, 1000, 1350, 1750, 2200, 2700, 3250 }
local DAY = 86400
local STIPEND = 20

local function track(id: string, xp: number): Track
	return { id = id, xp = xp, claimedFree = {}, claimedPremium = {} }
end

return {
	name = "subscriptions",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		-- stipend: once per UTC day, only for subscribers, no back pay.
		local today = 20000
		local coins, day = SeasonTrack.stipend(today - 1, today * DAY + 3600, true, STIPEND)
		expect(
			ctx,
			"stipend_new_day",
			coins == 20 and day == today,
			"a subscriber gets 20 coins on a new day, got " .. tostring(coins) .. " on day " .. tostring(day)
		)
		local twice, sameDay = SeasonTrack.stipend(today, today * DAY + 7200, true, STIPEND)
		expect(
			ctx,
			"stipend_same_day",
			twice == 0 and sameDay == today,
			"a second join the same day pays 0, got " .. tostring(twice)
		)
		local lapsed, kept = SeasonTrack.stipend(today - 1, today * DAY, false, STIPEND)
		expect(
			ctx,
			"stipend_not_subscribed",
			lapsed == 0 and kept == today - 1,
			"no subscription, no stipend, and the saved day stays, got " .. tostring(lapsed) .. ", " .. tostring(kept)
		)
		local away, after = SeasonTrack.stipend(today - 5, (today + 1) * DAY - 1, true, STIPEND)
		expect(
			ctx,
			"stipend_no_back_pay",
			away == 20 and after == today,
			"five days away still pays one stipend, got " .. tostring(away) .. " on day " .. tostring(after)
		)

		-- tier: cumulative thresholds.
		expect(ctx, "tier_zero", SeasonTrack.tier(99, TIERS) == 0, "99 XP has reached no tier")
		expect(ctx, "tier_edge", SeasonTrack.tier(250, TIERS) == 2, "250 XP is exactly tier 2")
		expect(ctx, "tier_top", SeasonTrack.tier(9999, TIERS) == 10, "more XP than the last tier is tier 10")

		-- addXp: only for the running season.
		local current = track("s1", 0)
		SeasonTrack.addXp(current, 120, "s1")
		local restWeek = SeasonTrack.addXp(current, 50, "")
		expect(
			ctx,
			"xp_rest_week",
			current.xp == 120 and restWeek == 120,
			"XP counts in season s1 and not in the rest week, got " .. tostring(current.xp)
		)

		-- claim: free for everyone, premium for Yard Crew.
		local t = track("s1", 300)
		expect(ctx, "claim_free", SeasonTrack.claim(t, TIERS, 1, false, false) == "ok", "a free tier 1 reward")
		expect(ctx, "claim_twice", SeasonTrack.claim(t, TIERS, 1, false, false) == "claimed", "tier 1 only once")
		expect(ctx, "claim_locked", SeasonTrack.claim(t, TIERS, 3, false, false) == "locked", "300 XP is not tier 3")
		expect(ctx, "claim_no_tier", SeasonTrack.claim(t, TIERS, 0, false, true) == "locked", "there is no tier 0")
		local guest = SeasonTrack.claim(t, TIERS, 2, true, false)
		expect(ctx, "claim_members_only", guest == "members-only", "premium needs Yard Crew, got " .. tostring(guest))
		local member = SeasonTrack.claim(t, TIERS, 2, true, true)
		expect(
			ctx,
			"claim_premium",
			member == "ok" and same(t.claimedPremium, { 2 }) and same(t.claimedFree, { 1 }),
			"a member claims premium tier 2 into claimedPremium, got " .. tostring(member)
		)

		-- claimable: what the UI marks, and what a new subscriber gets.
		local late = track("s1", 500)
		table.insert(late.claimedFree, 2)
		local asGuest = SeasonTrack.claimable(late, TIERS, false)
		expect(
			ctx,
			"claimable_guest",
			same(asGuest.free, { 1, 3 }) and #asGuest.premium == 0,
			"a guest at 500 XP has free 1 and 3, got " .. show(asGuest.free) .. " and " .. show(asGuest.premium)
		)
		local asMember = SeasonTrack.claimable(late, TIERS, true)
		expect(
			ctx,
			"claimable_mid_season",
			same(asMember.premium, { 1, 2, 3 }),
			"subscribing mid-season unlocks every premium tier already reached, got " .. show(asMember.premium)
		)

		-- rollover: a new season id resets the track and hands back leftovers.
		local old = track("s1", 260)
		table.insert(old.claimedFree, 1)
		local leftovers = SeasonTrack.rollover(old, "s2", TIERS, true)
		expect(
			ctx,
			"rollover_leftovers",
			same(leftovers.free, { 2 }) and same(leftovers.premium, { 1, 2 }),
			"unclaimed s1 rewards come back, got " .. show(leftovers.free) .. " and " .. show(leftovers.premium)
		)
		expect(
			ctx,
			"rollover_reset",
			old.id == "s2" and old.xp == 0 and #old.claimedFree == 0 and #old.claimedPremium == 0,
			"the track starts s2 empty, got " .. old.id .. " with " .. tostring(old.xp) .. " XP"
		)
		local again = SeasonTrack.rollover(old, "s2", TIERS, true)
		expect(
			ctx,
			"rollover_same_season",
			#again.free == 0 and #again.premium == 0 and old.id == "s2",
			"loading again in the same season changes nothing"
		)
		local fresh = track("", 0)
		local none = SeasonTrack.rollover(fresh, "s1", TIERS, false)
		expect(
			ctx,
			"rollover_first_season",
			#none.free == 0 and #none.premium == 0 and fresh.id == "s1",
			"a profile from before seasons existed joins s1 with nothing to hand back"
		)
	end,
}
