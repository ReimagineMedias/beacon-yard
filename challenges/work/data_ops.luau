--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Player data operations: the pure half of two support tools.
--
-- Restore: a player reports lost coins. Open Cloud lists the revisions of
-- their ProfileStore entry (BeaconYard_v2, key Player_<UserId>). pickRevision
-- chooses the last good one before the incident, restoredData merges it into
-- the current profile without taking anything away, and canWrite refuses
-- while a server holds the profile (value.MetaData.ActiveSession is a table).
--
-- Erasure: rtbfTemplates is the user_data_templates config that lets Roblox
-- delete every key named after a user. receiptRowBelongs finds the old
-- r_<purchaseId> rows, whose key has no user id in it, so no template can
-- match them. parseErasure reads a Right to Erasure webhook payload (already
-- JSON-decoded and signature-checked) and returns the user id to erase, or
-- nil when the request is not one this game must act on.
-- Do not edit player-data-ops.luau.

export type ProfileData = {
	coins: number,
	speedOwned: boolean,
	legacyImported: boolean,
	onboardingStep: number,
	recentPurchaseIds: { string },
}

-- One item from the Open Cloud listRevisions response.
export type Revision = {
	revisionId: string,
	revisionCreateTime: string, -- RFC 3339 in UTC, such as "2026-11-20T14:00:00Z"
	state: string?, -- "ACTIVE" or "DELETED"
}

local DataOps = {}

-- How many purchase ids the profile keeps (the same cap as ReceiptRules).
DataOps.MAX_PURCHASE_IDS = 50

-- The revision to restore: the newest one created before the incident.
function DataOps.pickRevision(revisions: { Revision }, incident: string): string?
	local first = revisions[1]
	if first == nil then
		return nil
	end
	return first.revisionId
end

-- The profile to write back: the snapshot, merged so the player loses nothing.
function DataOps.restoredData(current: ProfileData, snapshot: ProfileData): ProfileData
	return table.clone(snapshot)
end

-- May a tool outside the game write this entry value now?
function DataOps.canWrite(entryValue: { [string]: any }?): boolean
	return true
end

-- The user_data_templates config for automated RTBF deletion.
function DataOps.rtbfTemplates(): { [string]: any }
	return {
		user_data_templates = {
			{
				key_template = {
					data_store_type = "STANDARD",
					data_store_name = "BeaconYard_v2",
					key_pattern = "Player_{userId}",
				},
			},
		},
	}
end

-- Does this r_<purchaseId> row (PurchaseId, PlayerId, ProductId, granted) belong to userId?
function DataOps.receiptRowBelongs(row: { [string]: any }?, userId: number): boolean
	return row ~= nil and row.UserId == userId
end

-- The user id to erase, or nil.
function DataOps.parseErasure(payload: { [string]: any }, startPlaceIds: { number }): number?
	local body = payload.EventPayload
	return if body then body.UserId else 0
end

return DataOps
