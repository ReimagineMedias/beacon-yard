--!strict

-- Starts from m14-ship.
-- Level 3 check for the player-data-ops lesson: a support restore that takes
-- nothing away, a write guard for live sessions, RTBF templates for every key
-- named after a user, and a Right to Erasure webhook reader.
-- Not part of the default suite. It reads Config and work/data_ops.luau only,
-- so it runs from the command bar in Edit or Play. No data store is touched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	PROFILE_STORE_NAME: string,
	DATASTORE_NAME: string,
	LEADERBOARD_STORE_NAME: string,
}

type ProfileData = {
	coins: number,
	speedOwned: boolean,
	legacyImported: boolean,
	onboardingStep: number,
	recentPurchaseIds: { string },
}
type Revision = { revisionId: string, revisionCreateTime: string, state: string? }

local Ops = require(script.Parent:WaitForChild("work"):WaitForChild("data_ops")) :: {
	MAX_PURCHASE_IDS: number,
	pickRevision: (revisions: { Revision }, incident: string) -> string?,
	restoredData: (current: ProfileData, snapshot: ProfileData) -> ProfileData,
	canWrite: (entryValue: { [string]: any }?) -> boolean,
	rtbfTemplates: () -> { [string]: any },
	receiptRowBelongs: (row: { [string]: any }?, userId: number) -> boolean,
	parseErasure: (payload: { [string]: any }, startPlaceIds: { number }) -> number?,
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

local function count(list: { string }, value: string): number
	local n = 0
	for _, item in list do
		if item == value then
			n += 1
		end
	end
	return n
end

-- Finds a key template by store name, or nil.
local function template(config: { [string]: any }, storeName: string): { [string]: any }?
	local list = config.user_data_templates
	if typeof(list) ~= "table" then
		return nil
	end
	for _, entry in list do
		local key = if typeof(entry) == "table" then entry.key_template else nil
		if typeof(key) == "table" and key.data_store_name == storeName then
			return key
		end
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	-- Revisions, deliberately out of order, as a page can come back.
	local revisions: { Revision } = {
		{ revisionId = "r-1500", revisionCreateTime = "2026-11-20T15:00:00Z", state = "ACTIVE" },
		{ revisionId = "r-1200", revisionCreateTime = "2026-11-20T12:00:00Z", state = "ACTIVE" },
		{ revisionId = "r-1400", revisionCreateTime = "2026-11-20T14:00:00Z", state = "ACTIVE" },
		{ revisionId = "r-1300", revisionCreateTime = "2026-11-20T13:00:00Z", state = "DELETED" },
	}
	expect(
		ctx,
		"pick_before_incident",
		Ops.pickRevision(revisions, "2026-11-20T14:30:00Z") == "r-1400",
		"the newest revision before 14:30 is r-1400"
	)
	expect(
		ctx,
		"pick_not_at_incident",
		Ops.pickRevision(revisions, "2026-11-20T14:00:00Z") == "r-1200",
		"a revision written at the incident time may already be bad; r-1300 is DELETED, so r-1200"
	)
	expect(
		ctx,
		"pick_none",
		Ops.pickRevision(revisions, "2026-11-20T11:00:00Z") == nil,
		"nothing is older than the incident, so return nil"
	)

	-- Restore merges, it does not overwrite.
	local current: ProfileData = {
		coins = 3,
		speedOwned = true,
		legacyImported = true,
		onboardingStep = 5,
		recentPurchaseIds = { "p-new" },
	}
	local snapshot: ProfileData = {
		coins = 240,
		speedOwned = false,
		legacyImported = false,
		onboardingStep = 3,
		recentPurchaseIds = { "p-old", "p-new" },
	}
	local restored = Ops.restoredData(current, snapshot)
	expect(ctx, "restore_coins", restored.coins == 240, "the snapshot's 240 coins should come back")
	local richer = Ops.restoredData({
		coins = 500,
		speedOwned = false,
		legacyImported = true,
		onboardingStep = 1,
		recentPurchaseIds = {},
	}, snapshot)
	expect(ctx, "restore_never_less", richer.coins == 500, "a restore never takes coins away (500 now, 240 then)")
	expect(ctx, "restore_speed", restored.speedOwned == true, "Speed bought after the snapshot is kept")
	expect(
		ctx,
		"restore_legacy",
		restored.legacyImported == true,
		"legacyImported must stay true, or the old BeaconYard_v1 coins are imported a second time"
	)
	expect(ctx, "restore_onboarding", restored.onboardingStep == 5, "the furthest onboarding step is kept")
	local ids = restored.recentPurchaseIds
	expect(
		ctx,
		"restore_purchase_ids",
		typeof(ids) == "table" and count(ids, "p-new") == 1 and count(ids, "p-old") == 1,
		"purchase ids from both copies are kept, each once, so no receipt can pay twice"
	)
	local many: { string } = {}
	for i = 1, 60 do
		table.insert(many, "c-" .. tostring(i))
	end
	local capped = Ops.restoredData({
		coins = 0,
		speedOwned = false,
		legacyImported = true,
		onboardingStep = 0,
		recentPurchaseIds = many,
	}, snapshot)
	expect(
		ctx,
		"restore_cap",
		#capped.recentPurchaseIds <= Ops.MAX_PURCHASE_IDS and count(capped.recentPurchaseIds, "c-60") == 1,
		"keep at most MAX_PURCHASE_IDS ids, and keep the newest"
	)
	expect(
		ctx,
		"restore_pure",
		current.coins == 3 and #current.recentPurchaseIds == 1 and snapshot.coins == 240,
		"restoredData must not change its inputs"
	)

	-- Never write over a live session.
	expect(
		ctx,
		"write_live_session",
		Ops.canWrite({ Data = {}, MetaData = { ActiveSession = { 123, "job" } } }) == false,
		"a server holds this profile; its next save would overwrite the restore"
	)
	expect(
		ctx,
		"write_released",
		Ops.canWrite({ Data = {}, MetaData = {} }) == true,
		"a released profile may be written"
	)
	expect(ctx, "write_not_profile", Ops.canWrite(nil) == false, "a missing or unreadable entry is not writable")

	-- RTBF templates: every key named after a user.
	local config = Ops.rtbfTemplates()
	local profile = template(config, Config.PROFILE_STORE_NAME)
	local legacy = template(config, Config.DATASTORE_NAME)
	local board = template(config, Config.LEADERBOARD_STORE_NAME)
	expect(
		ctx,
		"rtbf_profile",
		profile ~= nil
			and profile.data_store_type == "STANDARD"
			and profile.key_pattern == "Player_{UserId}"
			and (profile.scope_pattern == nil or profile.scope_pattern == "global"),
		"the profile key is Player_{UserId} in the standard store (the token is case-sensitive)"
	)
	expect(
		ctx,
		"rtbf_legacy",
		legacy ~= nil and legacy.data_store_type == "STANDARD" and legacy.key_pattern == "{UserId}",
		"the old BeaconYard_v1 record is keyed by the bare user id"
	)
	expect(
		ctx,
		"rtbf_leaderboard",
		board ~= nil and board.data_store_type == "ORDERED" and board.key_pattern == "{UserId}",
		"the best-match leaderboard is an ordered store keyed by the user id"
	)

	-- Receipt rows have no user id in the key.
	local row = { PurchaseId = "p-1", PlayerId = 777, ProductId = 5, granted = true }
	expect(ctx, "receipt_match", Ops.receiptRowBelongs(row, 777) == true, "PlayerId 777 is this user's row")
	expect(ctx, "receipt_other", Ops.receiptRowBelongs(row, 778) == false, "another user's row must be kept")
	expect(ctx, "receipt_junk", Ops.receiptRowBelongs(nil, 777) == false, "a missing row belongs to nobody")

	-- The webhook payload.
	local places = { 4100 }
	local good = {
		NotificationId = "n-1",
		EventType = "RightToErasureRequest",
		EventTime = "2026-11-25T10:00:00Z",
		EventPayload = { UserId = 777, GameIds = { 9900, 4100 } },
	}
	expect(ctx, "erasure_ok", Ops.parseErasure(good, places) == 777, "a valid request for this game returns 777")
	local otherGame = table.clone(good)
	otherGame.EventPayload = { UserId = 777, GameIds = { 9900 } }
	expect(
		ctx,
		"erasure_other_game",
		Ops.parseErasure(otherGame, places) == nil,
		"the request lists start places that are not this game"
	)
	local sample = table.clone(good)
	sample.EventType = "SampleNotification"
	expect(ctx, "erasure_wrong_type", Ops.parseErasure(sample, places) == nil, "a Test Response is not an erasure")
	local broken = table.clone(good)
	broken.EventPayload = { UserId = "777; drop", GameIds = { 4100 } }
	expect(
		ctx,
		"erasure_bad_id",
		Ops.parseErasure(broken, places) == nil,
		"the user id must be a positive whole number"
	)
	local empty = table.clone(good)
	empty.EventPayload = nil
	expect(
		ctx,
		"erasure_no_payload",
		Ops.parseErasure(empty, places) == nil,
		"a payload with no EventPayload is ignored"
	)

	print("TEST SUITE DONE")
end

return {
	name = "player-data-ops",
	milestone = "m14-ship",
	run = run,
}
