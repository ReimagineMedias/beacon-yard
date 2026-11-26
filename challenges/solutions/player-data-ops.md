# Player data operations level 3: restore and erasure

Starts from `m14-ship`.

The check is `challenges/player-data-ops.luau`. It is not part of the default suite and it touches no data store. You edit `challenges/work/data_ops.luau`. It reads `Config` and the learner file only, so it runs from the command bar in Edit or Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("player-data-ops", "player-data-ops-tools")
```

What the stock file gets wrong, and what the test expects:

- `pickRevision` returns the first revision in the list. A page of revisions is not guaranteed to be in the order you want, a revision written at the incident time may already hold the bad value, and a `DELETED` revision is not a profile. Pick the newest revision strictly before the incident that is not deleted. RFC 3339 times in UTC with the same format sort correctly as strings.
- `restoredData` copies the whole snapshot. That takes away what the player earned or bought after it and sets `legacyImported` back to false, so the next session imports the old `BeaconYard_v1` coins a second time. Merge field by field: the higher coins, Speed if either copy owns it, `legacyImported` if either is true, the furthest onboarding step, and both purchase id lists (each id once, newest kept, at most 50). Never change the inputs.
- `canWrite` always says yes. While `MetaData.ActiveSession` is a table, a server holds the profile and its next save overwrites the restore. Refuse, and refuse a missing entry.
- `rtbfTemplates` lists only the profile, with the token as `{userId}`. The token is case-sensitive: `{UserId}`. Beacon Yard has three keys named after a user: `Player_{UserId}` in `BeaconYard_v2`, `{UserId}` in `BeaconYard_v1` and `{UserId}` in the ordered `BeaconYard_BestMatch`. The default scope is `global`.
- `receiptRowBelongs` reads a `UserId` field that the rows do not have. The old `r_<purchaseId>` rows store `PlayerId`.
- `parseErasure` trusts the payload. Check `EventType`, a positive whole `UserId`, and that `GameIds` (start place ids) includes one of yours.

## Sketch

`work/data_ops.luau`

```lua
function DataOps.pickRevision(revisions: { Revision }, incident: string): string?
	local best: Revision? = nil
	for _, revision in revisions do
		local before = revision.revisionCreateTime < incident
		if before and revision.state ~= "DELETED" then
			if best == nil or revision.revisionCreateTime > best.revisionCreateTime then
				best = revision
			end
		end
	end
	return if best then best.revisionId else nil
end

function DataOps.restoredData(current: ProfileData, snapshot: ProfileData): ProfileData
	local ids: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, list in { snapshot.recentPurchaseIds, current.recentPurchaseIds } do
		for _, id in list do
			if not seen[id] then
				seen[id] = true
				table.insert(ids, id)
			end
		end
	end
	while #ids > DataOps.MAX_PURCHASE_IDS do
		table.remove(ids, 1)
	end
	return {
		coins = math.max(current.coins, snapshot.coins),
		speedOwned = current.speedOwned or snapshot.speedOwned,
		legacyImported = current.legacyImported or snapshot.legacyImported,
		onboardingStep = math.max(current.onboardingStep, snapshot.onboardingStep),
		recentPurchaseIds = ids,
	}
end

function DataOps.canWrite(entryValue: { [string]: any }?): boolean
	if typeof(entryValue) ~= "table" or typeof(entryValue.Data) ~= "table" then
		return false
	end
	local meta = entryValue.MetaData
	return typeof(meta) == "table" and meta.ActiveSession == nil
end

local function keyTemplate(kind: string, storeName: string, pattern: string): { [string]: any }
	return {
		key_template = {
			data_store_type = kind,
			data_store_name = storeName,
			key_pattern = pattern,
			scope_pattern = "global",
		},
	}
end

function DataOps.rtbfTemplates(): { [string]: any }
	return {
		user_data_templates = {
			keyTemplate("STANDARD", "BeaconYard_v2", "Player_{UserId}"),
			keyTemplate("STANDARD", "BeaconYard_v1", "{UserId}"),
			keyTemplate("ORDERED", "BeaconYard_BestMatch", "{UserId}"),
		},
	}
end

function DataOps.receiptRowBelongs(row: { [string]: any }?, userId: number): boolean
	return typeof(row) == "table" and row.PlayerId == userId
end

function DataOps.parseErasure(payload: { [string]: any }, startPlaceIds: { number }): number?
	if payload.EventType ~= "RightToErasureRequest" then
		return nil
	end
	local body = payload.EventPayload
	if typeof(body) ~= "table" then
		return nil
	end
	local userId = body.UserId
	if typeof(userId) ~= "number" or userId < 1 or userId % 1 ~= 0 then
		return nil
	end
	local games = body.GameIds
	if typeof(games) ~= "table" then
		return nil
	end
	for _, gameId in games do
		if table.find(startPlaceIds, gameId) then
			return userId
		end
	end
	return nil
end
```

## Using it outside the test

- The restore tool (Lune) lists revisions with `GET .../data-stores/BeaconYard_v2/entries/Player_<id>:listRevisions` (scope `universe-datastores.versions:list`), reads one with `entries/Player_<id>@<revisionId>`, reads the current entry, stops unless `canWrite`, then writes the current envelope with `Data = restoredData(current.Data, old.Data)` and the current `etag`, so a write that raced it fails instead of overwriting.
- Publish the three templates through the Data Stores Manager's RTBF Deletion tab (or the Configs API). Roblox then deletes those keys when it processes a request. The `r_` rows still need your webhook or a monthly sweep: list keys with the prefix `r_` in `BeaconYard_v1`, read each, delete the ones `receiptRowBelongs` to the user.
- Verify the webhook signature before `parseErasure`, ignore a `NotificationId` you have already handled, and answer with a 2xx within 5 seconds.

Passes: `pick_before_incident`, `pick_not_at_incident`, `pick_none`, `restore_coins`, `restore_never_less`, `restore_speed`, `restore_legacy`, `restore_onboarding`, `restore_purchase_ids`, `restore_cap`, `restore_pure`, `write_live_session`, `write_released`, `write_not_profile`, `rtbf_profile`, `rtbf_legacy`, `rtbf_leaderboard`, `receipt_match`, `receipt_other`, `receipt_junk`, `erasure_ok`, `erasure_other_game`, `erasure_wrong_type`, `erasure_bad_id`, `erasure_no_payload`.
