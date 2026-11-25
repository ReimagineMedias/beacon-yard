--!strict

-- Starts from m14-ship.
-- Learner file. The rules behind the Yard Crew subscription and the
-- Scrap Rush season track, as pure functions with no Roblox services in
-- them. Do not edit subscriptions.luau.
--
-- A track lives in the player's profile. Its id is the season it belongs
-- to; the season that is running now comes from Experience Configs, and
-- "" means no season is running (the rest week between seasons).
-- tiers is a list of cumulative XP thresholds, lowest first: with
-- { 100, 250 } a player reaches tier 1 at 100 XP and tier 2 at 250 XP.
-- subscribed is what MarketplaceService said about Yard Crew this
-- session. It is never stored in the profile.
--
--   stipend(lastDay, now, subscribed, amount) is the Yard Crew daily
--   coins. A day is math.floor(now / DAY_SECONDS), so it starts at
--   midnight UTC. Returns the coins to grant and the day to save: amount
--   and today when the player is subscribed and today is after lastDay,
--   otherwise 0 and lastDay unchanged. Missed days are not paid back.
--
--   tier(xp, tiers) is how many thresholds xp has reached.
--
--   addXp(track, amount, seasonId) adds XP only when seasonId is not ""
--   and the track belongs to that season. Returns the track's XP.
--
--   claim(track, tiers, index, premium, subscribed) claims one reward and
--   returns the first reason that fails, checked in this order, or "ok":
--     "locked"        index is not a tier the track has reached (or is
--                     not a tier at all)
--     "members-only"  premium is true and the player is not subscribed
--     "claimed"       that reward was already claimed
--   On "ok" the index is added to track.claimedFree, or to
--   track.claimedPremium when premium is true.
--
--   claimable(track, tiers, subscribed) lists the reached, unclaimed tier
--   indexes, lowest first, as { free = {...}, premium = {...} }. premium
--   is empty unless subscribed. A player who subscribes mid-season sees
--   every premium tier they already reached.
--
--   rollover(track, seasonId, tiers, subscribed) runs when the profile
--   loads. When the track already belongs to seasonId it changes nothing
--   and returns empty lists. Otherwise it returns claimable() for the old
--   track (empty lists when the old id was ""), so the caller can award
--   the leftovers, then resets the track in place to seasonId with 0 XP
--   and nothing claimed.

export type Track = {
	id: string,
	xp: number,
	claimedFree: { number },
	claimedPremium: { number },
}

export type Rewards = {
	free: { number },
	premium: { number },
}

local SeasonTrack = {}

SeasonTrack.DAY_SECONDS = 86400

function SeasonTrack.stipend(lastDay: number, now: number, subscribed: boolean, amount: number): (number, number)
	return amount, lastDay
end

function SeasonTrack.tier(xp: number, tiers: { number }): number
	return 0
end

function SeasonTrack.addXp(track: Track, amount: number, seasonId: string): number
	track.xp += amount
	return track.xp
end

function SeasonTrack.claim(
	track: Track,
	tiers: { number },
	index: number,
	premium: boolean,
	subscribed: boolean
): string
	return "ok"
end

function SeasonTrack.claimable(track: Track, tiers: { number }, subscribed: boolean): Rewards
	return { free = {}, premium = {} }
end

function SeasonTrack.rollover(track: Track, seasonId: string, tiers: { number }, subscribed: boolean): Rewards
	return { free = {}, premium = {} }
end

return SeasonTrack
