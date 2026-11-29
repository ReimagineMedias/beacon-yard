--!strict

-- Profile patches (m17): the safe way to repair a player's coins after an
-- incident. A restore must never write a profile a server still has open,
-- because the ProfileStore session lock belongs to the player and the next
-- save of that open profile would overwrite the write. So the repair is
-- stored as a patch in a separate DataStore (Config.PATCH_STORE_NAME, key
-- u_<userId>, a list of patches), and DataService applies it when that
-- player's profile next loads. The profile remembers the newest 50 applied
-- ids (appliedPatchIds), so a patch that is delivered twice, or that could
-- not be cleared from the store, changes nothing the second time.
--
-- This module is pure: it only reads a patch list and changes a profile
-- table in memory. DataService does the DataStore calls and the logging.
--
-- A patch is { id, coins, reason }: id is unique per repair (for example
-- shield-4coin-<userId>), coins is a change to the balance (negative takes
-- coins back, never below 0), reason is a short phrase for the log.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinSplit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CoinSplit"))

export type Patch = {
	id: string,
	-- The change to the balance.
	coins: number,
	reason: string,
}

-- The fields of a profile this module reads and writes.
export type PatchData = {
	coins: number,
	boughtCoins: number,
	appliedPatchIds: { string },
}

local ProfilePatches = {}

-- The profile keeps this many applied ids, newest last.
ProfilePatches.APPLIED_LIMIT = 50
-- Longest id and reason a patch may have.
ProfilePatches.MAX_TEXT = 60

local function isText(value: unknown): boolean
	return typeof(value) == "string" and value ~= "" and #(value :: string) <= ProfilePatches.MAX_TEXT
end

-- The stored value is data nobody checked, so a patch is read defensively:
-- the patch, or nil when it is not a { id, coins, reason } with a short id
-- and reason and a finite whole number of coins.
function ProfilePatches.read(raw: unknown): Patch?
	if typeof(raw) ~= "table" then
		return nil
	end
	local row = raw :: { [string]: unknown }
	local coins = row.coins
	if not isText(row.id) or not isText(row.reason) or typeof(coins) ~= "number" then
		return nil
	end
	local delta = coins :: number
	if delta ~= delta or delta == math.huge or delta == -math.huge or delta ~= math.floor(delta) then
		return nil
	end
	return { id = row.id :: string, coins = delta, reason = row.reason :: string }
end

-- The patches that still need applying, in stored order: valid ones whose
-- id is not in appliedIds, with a repeated id counted once.
function ProfilePatches.pending(patches: { unknown }, appliedIds: { string }): { Patch }
	local out: { Patch } = {}
	local seen: { [string]: boolean } = {}
	for _, raw in patches do
		local patch = ProfilePatches.read(raw)
		if patch ~= nil and table.find(appliedIds, patch.id) == nil and not seen[patch.id] then
			seen[patch.id] = true
			table.insert(out, patch)
		end
	end
	return out
end

-- Applies one patch to the profile and records its id. A negative patch
-- takes earned coins first and never goes below 0 (CoinSplit). Returns
-- false and changes nothing when the id was already applied.
function ProfilePatches.apply(data: PatchData, patch: Patch): boolean
	if table.find(data.appliedPatchIds, patch.id) ~= nil then
		return false
	end
	if patch.coins >= 0 then
		data.coins += patch.coins
	else
		local take = math.min(-patch.coins, data.coins)
		local coins, bought = CoinSplit.spend(data.coins, data.boughtCoins, take)
		if coins ~= nil and bought ~= nil then
			data.coins = coins
			data.boughtCoins = bought
		end
	end
	table.insert(data.appliedPatchIds, patch.id)
	while #data.appliedPatchIds > ProfilePatches.APPLIED_LIMIT do
		table.remove(data.appliedPatchIds, 1)
	end
	return true
end

return ProfilePatches
