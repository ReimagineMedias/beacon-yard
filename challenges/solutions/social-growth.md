# Social growth, level 3: invites, referrals, notifications, events

Starts from `m14-ship`.

The check is `challenges/social-growth.luau`. It is not part of the default suite. You edit `challenges/work/social_rules.luau`. It needs no published game, no friends online and no API key: it checks the rules that decide when Beacon Yard asks, rewards and notifies, which is where these features go wrong.

```lua
require(game.ReplicatedStorage.GameTests.challenges["social-growth"]).run(nil)
```

- `offer_after_loss`, `no_offer_after_win`, `offer_cooldown`, `offer_session_cap`: the "Call your crew" button appears after a lost drill, at most twice a session and five minutes apart. An invite prompt that pops up every round is the fastest way to teach players to close it.
- `referral_none_without_referrer`, `referral_no_self`: `ReferredByPlayerId` can be missing or 0, and a player must not earn from their own id.
- `referral_waits_for_drill`, `referral_grants`, `referral_once`: the reward waits until the friend finishes a drill, then pays once. `GetJoinData` travels with the client, so a reward on join alone is easy to farm with alternate accounts.
- `credit_first`, `credit_cap`, `credit_new_day`: one referrer earns at most three rewards a day, and the count starts again each day.
- `body_source`, `body_payload`, `body_rejects_bad_input`: the Open Cloud user-notification body, with the 200-byte launch data limit.
- `event_skips_running`, `event_none`: RSVP only works before an event starts, so skip events that are already running.

The stock file shows the button every time, pays every referral, never counts, sends an empty body and picks the first event. It fails 15 of the 17 checks.

## Sketch

`work/social_rules.luau`

```lua
function Social.shouldOfferInvite(state: OfferState): boolean
	if state.survived then
		return false
	end
	if state.offersThisSession >= Social.MAX_OFFERS_PER_SESSION then
		return false
	end
	local last = state.lastOfferAt
	if last ~= nil and state.now - last < Social.OFFER_COOLDOWN_SECONDS then
		return false
	end
	return true
end

function Social.referralOutcome(
	inviteeId: number,
	referredBy: number?,
	record: InviteeRecord,
	firstDrillDone: boolean
): string
	if referredBy == nil or referredBy == 0 or referredBy == inviteeId then
		return "none"
	end
	if record.referralSettled then
		return "none"
	end
	if not firstDrillDone then
		return "wait"
	end
	return "grant"
end

function Social.creditReferrer(state: ReferrerDay?, today: number): (boolean, ReferrerDay)
	local current: ReferrerDay = if state ~= nil and state.day == today then state else { day = today, count = 0 }
	if current.count >= Social.REFERRER_DAILY_CAP then
		return false, current
	end
	return true, { day = today, count = current.count + 1 }
end

function Social.notificationBody(
	universeId: number,
	messageId: string,
	friendUserId: number,
	launchData: string
): { [string]: unknown }?
	if universeId <= 0 or messageId == "" or #launchData > Social.MAX_LAUNCH_DATA_BYTES then
		return nil
	end
	return {
		source = { universe = string.format("universes/%d", universeId) },
		payload = {
			message_id = messageId,
			type = "MOMENT",
			parameters = {
				["userId-friend"] = { int64_value = friendUserId },
			},
			join_experience = { launch_data = launchData },
			analytics_data = { category = "referral" },
		},
	}
end

function Social.eventToPrompt(events: { EventInfo }): string?
	for _, event in events do
		if not event.HasStarted and not event.HasEnded then
			return event.Id
		end
	end
	return nil
end
```

In the game, `RoundService` already knows who survived (`awardSurvival`). A server module would fire a `CrewCall` remote to each player for whom `shouldOfferInvite` is true, and the client would show a button that calls `SocialService:CanSendGameInviteAsync` and then `SocialService:PromptGameInvite` with an `ExperienceInviteOptions` whose `LaunchData` is `crew`. `referralOutcome` runs on `PlayerAdded` and again after the friend's first survived drill, with `referralSettled` saved in the friend's ProfileStore profile in the same write as the coins. The referrer may be in another server or offline, so store the pending credit under the referrer's id (for example with `UpdateAsync` on a small `Referrals` data store) and apply it with `creditReferrer` when the referrer's profile next loads. `notificationBody` is what a server or a Lune script posts to `https://apis.roblox.com/cloud/v2/users/{userId}/notifications` with an API key. Beacon Yard's `src/` does none of this yet.
