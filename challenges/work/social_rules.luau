--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Five small rules from the social growth lesson. Do not edit
-- social-growth.luau.
--
-- None of these call Roblox. The server code would pass in what it already
-- knows (the round result, GetJoinData().ReferredByPlayerId, the profile,
-- os.time()), so the rules can be tested without a published game.

local Social = {}

-- Show the "Call your crew" button at most this often, and this many times
-- in one session.
Social.OFFER_COOLDOWN_SECONDS = 300
Social.MAX_OFFERS_PER_SESSION = 2

-- One referrer earns at most this many referral rewards per UTC day.
Social.REFERRER_DAILY_CAP = 3

-- Open Cloud limits join_experience.launch_data to 200 bytes.
Social.MAX_LAUNCH_DATA_BYTES = 200

export type OfferState = {
	survived: boolean,
	offersThisSession: number,
	lastOfferAt: number?,
	now: number,
}

export type InviteeRecord = {
	referralSettled: boolean,
}

export type ReferrerDay = {
	day: number,
	count: number,
}

export type EventInfo = {
	Id: string,
	HasStarted: boolean,
	HasEnded: boolean,
}

-- True when the player should see the "Call your crew" button: they did
-- not survive the drill, they have seen it fewer than MAX_OFFERS_PER_SESSION
-- times, and the last offer (if any) was at least OFFER_COOLDOWN_SECONDS ago.
function Social.shouldOfferInvite(state: OfferState): boolean
	return true
end

-- What to do with a referral for this invitee. referredBy is the
-- ReferredByPlayerId from GetJoinData, which can be missing or 0.
--   "none"  no reward ever: no referrer, a self-referral, or already settled
--   "wait"  a real referral, but the invitee has not finished a drill yet
--   "grant" reward both players now, then mark the record settled
function Social.referralOutcome(
	inviteeId: number,
	referredBy: number?,
	record: InviteeRecord,
	firstDrillDone: boolean
): string
	return "grant"
end

-- Counts one referral reward for the referrer on day `today` (a whole
-- number of days, such as os.time() // 86400). Returns whether the reward
-- is allowed and the referrer's new record. A record from an earlier day
-- starts again from 0. At the cap, the reward is refused and the record
-- does not change.
function Social.creditReferrer(state: ReferrerDay?, today: number): (boolean, ReferrerDay)
	return true, state or { day = today, count = 0 }
end

-- The JSON body (as a Luau table) for POST
-- https://apis.roblox.com/cloud/v2/users/{userId}/notifications, for a
-- notification string with a {userId-friend} parameter. Returns nil when the
-- universe id is not positive, the message id is empty, or launchData is
-- longer than MAX_LAUNCH_DATA_BYTES. The analytics category is "referral".
function Social.notificationBody(
	universeId: number,
	messageId: string,
	friendUserId: number,
	launchData: string
): { [string]: unknown }?
	return {}
end

-- The id of the event to show an RSVP prompt for. The list comes from
-- SocialService:GetUpcomingExperienceEventsAsync(), soonest first, and can
-- include an event that is already running. RSVP only works before an
-- event starts, so pick the first event that has neither started nor
-- ended. nil when there is none.
function Social.eventToPrompt(events: { EventInfo }): string?
	local first = events[1]
	return if first then first.Id else nil
end

return Social
