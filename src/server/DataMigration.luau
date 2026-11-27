--!strict

-- The saved player record changed shape at m10. Up to m09, DataService
-- wrote its own record to the DataStore BeaconYard_v1, keyed by UserId:
--
--   { coins = 120, speedOwned = true, sessionJob = "...", sessionAt = <os.time()> }
--
-- From m10, ProfileStore owns the record in BeaconYard_v2 and keeps its
-- own session lock, so sessionJob and sessionAt are gone. This module is
-- the bridge. It is pure: no DataStore calls, so the tests can feed it
-- any old record. DataService reads the old record once per player and
-- hands it to apply().

export type ProfileData = {
	coins: number,
	speedOwned: boolean,
	-- True once this profile has looked for a BeaconYard_v1 record, found
	-- or not. A failed read leaves it false, so the next session retries.
	legacyImported: boolean,
	-- The furthest onboarding funnel step logged for this player (m12).
	onboardingStep: number,
	-- The last 50 developer product purchase ids this profile was paid
	-- for (m14). The id is saved in the same write as the coins, so a
	-- receipt Roblox delivers again is recognised. See ReceiptRules.
	recentPurchaseIds: { string },
}

export type LegacyRecord = {
	coins: number,
	speedOwned: boolean,
}

local DataMigration = {}

-- What a brand-new player starts with. ProfileStore copies this table
-- for a key that has never been saved, and Reconcile() fills any field a
-- later milestone adds: a profile saved before recentPurchaseIds existed
-- gets an empty list the next time it loads.
function DataMigration.template(): ProfileData
	return {
		coins = 0,
		speedOwned = false,
		legacyImported = false,
		onboardingStep = 0,
		recentPurchaseIds = {},
	}
end

-- Fills every field a later milestone added, the way ProfileStore's
-- Reconcile does for a stored profile: a missing key gets the template's
-- value (tables copied), a key that is present is left alone, nested
-- tables are filled the same way. Pure, so the frozen fixtures in
-- DataMigration.spec can prove every old profile shape loads complete.
function DataMigration.reconcile(data: { [string]: unknown }): { [string]: unknown }
	local function fill(target: { [string]: unknown }, template: { [string]: unknown })
		for key, value in template do
			local current = target[key]
			if current == nil then
				target[key] = if typeof(value) == "table" then table.clone(value :: { [string]: unknown }) else value
			elseif typeof(current) == "table" and typeof(value) == "table" then
				fill(current :: { [string]: unknown }, value :: { [string]: unknown })
			end
		end
	end
	fill(data, (DataMigration.template() :: unknown) :: { [string]: unknown })
	return data
end

-- Reads a BeaconYard_v1 value. Anything that is not a table (nil for a
-- player who never played before m10) returns nil. Bad fields fall back
-- to 0 and false rather than failing the whole import.
function DataMigration.readLegacy(raw: unknown): LegacyRecord?
	if typeof(raw) ~= "table" then
		return nil
	end
	local record = raw :: { [string]: unknown }
	local coins = 0
	local storedCoins = record.coins
	if
		typeof(storedCoins) == "number"
		and storedCoins == storedCoins
		and storedCoins >= 0
		and storedCoins < math.huge
	then
		coins = math.floor(storedCoins)
	end
	return {
		coins = coins,
		speedOwned = record.speedOwned == true,
	}
end

-- Folds an old record into a profile once. Coins add up and speed is
-- kept if either side owns it, so a profile that already earned coins
-- before a retry loses nothing. Returns true when something was copied.
function DataMigration.apply(data: ProfileData, raw: unknown): boolean
	if data.legacyImported then
		return false
	end
	data.legacyImported = true
	local legacy = DataMigration.readLegacy(raw)
	if legacy == nil then
		return false
	end
	data.coins += legacy.coins
	data.speedOwned = data.speedOwned or legacy.speedOwned
	return true
end

return DataMigration
