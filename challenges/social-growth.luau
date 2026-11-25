--!strict

-- Starts from m14-ship.
-- Level 3 check for the social growth lesson. It reads only
-- work/social_rules.luau: when to offer an invite, when a referral pays,
-- the referrer's daily cap, the Open Cloud notification body and which
-- event to RSVP for. It needs no published game, no friends online and no
-- API key. Not part of the default suite.

type OfferState = {
	survived: boolean,
	offersThisSession: number,
	lastOfferAt: number?,
	now: number,
}

type ReferrerDay = {
	day: number,
	count: number,
}

type EventInfo = {
	Id: string,
	HasStarted: boolean,
	HasEnded: boolean,
}

local Social = require(script.Parent:WaitForChild("work"):WaitForChild("social_rules")) :: {
	OFFER_COOLDOWN_SECONDS: number,
	MAX_OFFERS_PER_SESSION: number,
	REFERRER_DAILY_CAP: number,
	MAX_LAUNCH_DATA_BYTES: number,
	shouldOfferInvite: (state: OfferState) -> boolean,
	referralOutcome: (
		inviteeId: number,
		referredBy: number?,
		record: { referralSettled: boolean },
		firstDrillDone: boolean
	) -> string,
	creditReferrer: (state: ReferrerDay?, today: number) -> (boolean, ReferrerDay),
	notificationBody: (
		universeId: number,
		messageId: string,
		friendUserId: number,
		launchData: string
	) -> { [string]: unknown }?,
	eventToPrompt: (events: { EventInfo }) -> string?,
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

-- Reads a nested field without erroring on a missing table.
local function dig(value: unknown, path: { string }): unknown
	local current = value
	for _, key in path do
		if typeof(current) ~= "table" then
			return nil
		end
		current = (current :: { [string]: unknown })[key]
	end
	return current
end

local function run(ctx: ChallengeCtx?)
	local cooldown = Social.OFFER_COOLDOWN_SECONDS
	local now = 10000

	expect(
		ctx,
		"offer_after_loss",
		Social.shouldOfferInvite({ survived = false, offersThisSession = 0, lastOfferAt = nil, now = now }),
		"a player who lost the drill and was never offered sees the button"
	)
	expect(
		ctx,
		"no_offer_after_win",
		not Social.shouldOfferInvite({ survived = true, offersThisSession = 0, lastOfferAt = nil, now = now }),
		"a player who survived is busy winning; no button"
	)
	expect(ctx, "offer_cooldown", not Social.shouldOfferInvite({
		survived = false,
		offersThisSession = 1,
		lastOfferAt = now - (cooldown - 1),
		now = now,
	}) and Social.shouldOfferInvite({
		survived = false,
		offersThisSession = 1,
		lastOfferAt = now - cooldown,
		now = now,
	}), "the button waits OFFER_COOLDOWN_SECONDS after the last offer, then may show again")
	expect(ctx, "offer_session_cap", not Social.shouldOfferInvite({
		survived = false,
		offersThisSession = Social.MAX_OFFERS_PER_SESSION,
		lastOfferAt = now - 100000,
		now = now,
	}), "after MAX_OFFERS_PER_SESSION offers the button stays away for the session")

	local fresh = { referralSettled = false }
	expect(
		ctx,
		"referral_none_without_referrer",
		Social.referralOutcome(200, nil, fresh, true) == "none"
			and Social.referralOutcome(200, 0, fresh, true) == "none",
		"no ReferredByPlayerId, or 0, is not a referral"
	)
	expect(
		ctx,
		"referral_no_self",
		Social.referralOutcome(200, 200, fresh, true) == "none",
		"a player cannot refer themselves"
	)
	expect(
		ctx,
		"referral_waits_for_drill",
		Social.referralOutcome(200, 100, fresh, false) == "wait",
		"a real referral pays only after the friend finishes a drill"
	)
	expect(
		ctx,
		"referral_grants",
		Social.referralOutcome(200, 100, fresh, true) == "grant",
		"a real referral with a finished drill pays both players"
	)
	expect(
		ctx,
		"referral_once",
		Social.referralOutcome(200, 100, { referralSettled = true }, true) == "none",
		"a settled referral never pays again, even after a rejoin"
	)

	local cap = Social.REFERRER_DAILY_CAP
	local okNew, newDay = Social.creditReferrer(nil, 20000)
	expect(
		ctx,
		"credit_first",
		okNew and newDay.day == 20000 and newDay.count == 1,
		"the first reward of the day is allowed and counts 1"
	)
	local okCap, atCap = Social.creditReferrer({ day = 20000, count = cap }, 20000)
	expect(
		ctx,
		"credit_cap",
		not okCap and atCap.day == 20000 and atCap.count == cap,
		"at the daily cap the reward is refused and the count stays the same"
	)
	local okNext, nextDay = Social.creditReferrer({ day = 19999, count = cap }, 20000)
	expect(
		ctx,
		"credit_new_day",
		okNext and nextDay.day == 20000 and nextDay.count == 1,
		"yesterday's count does not block today"
	)

	local body = Social.notificationBody(4242, "msg-1", 300, "ref=crew")
	expect(
		ctx,
		"body_source",
		dig(body, { "source", "universe" }) == "universes/4242",
		"source.universe is universes/<id>"
	)
	expect(
		ctx,
		"body_payload",
		dig(body, { "payload", "message_id" }) == "msg-1"
			and dig(body, { "payload", "type" }) == "MOMENT"
			and dig(body, { "payload", "parameters", "userId-friend", "int64_value" }) == 300
			and dig(body, { "payload", "join_experience", "launch_data" }) == "ref=crew"
			and dig(body, { "payload", "analytics_data", "category" }) == "referral",
		"payload needs message_id, type MOMENT, the userId-friend parameter, launch data and the referral category"
	)
	expect(
		ctx,
		"body_rejects_bad_input",
		Social.notificationBody(0, "msg-1", 300, "x") == nil
			and Social.notificationBody(4242, "", 300, "x") == nil
			and Social.notificationBody(4242, "msg-1", 300, string.rep("a", Social.MAX_LAUNCH_DATA_BYTES + 1)) == nil
			and Social.notificationBody(4242, "msg-1", 300, string.rep("a", Social.MAX_LAUNCH_DATA_BYTES)) ~= nil,
		"no universe, no message id, or launch data over 200 bytes gives nil; exactly 200 is fine"
	)

	local events: { EventInfo } = {
		{ Id = "running", HasStarted = true, HasEnded = false },
		{ Id = "scrap-rush", HasStarted = false, HasEnded = false },
		{ Id = "later", HasStarted = false, HasEnded = false },
	}
	expect(
		ctx,
		"event_skips_running",
		Social.eventToPrompt(events) == "scrap-rush",
		"a running event cannot take an RSVP, so the next upcoming one is picked"
	)
	expect(
		ctx,
		"event_none",
		Social.eventToPrompt({}) == nil
			and Social.eventToPrompt({ { Id = "running", HasStarted = true, HasEnded = false } }) == nil,
		"no upcoming event means no prompt"
	)

	print("TEST SUITE DONE")
end

return {
	name = "social-growth",
	milestone = "m14-ship",
	run = run,
}
