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
	-- The last 50 profile patch ids applied (m17, ProfilePatches), so a
	-- repair stored for this player applies once.
	appliedPatchIds: { string },
	-- The part of coins that came from the Coin Pack (Robux). A Rebuild
	-- never takes it, and spending uses earned coins first (CoinSplit).
	-- Always 0 <= boughtCoins <= coins.
	boughtCoins: number,
	-- The design pass (m16). Upgrade tiers and rebuilds use the names of
	-- ProgressionCurves.ProgressionProfile; wrenchWear counts drills since
	-- the last wrench repair. Reconcile fills them for old profiles, and
	-- renameDesignFields moves the shape an early design-pass build saved.
	wrenchTier: number,
	shieldTier: number,
	prestigeCount: number,
	wrenchWear: number,
	markers: { string },
	drills: number,
	-- The quest board and the streak (m16, the retention lesson): the UTC
	-- day and week the slots were drawn for, three daily slots, one weekly
	-- slot, and the streak state Quests.advanceStreak keeps.
	questDayKey: number,
	questWeekKey: number,
	dailySlots: { QuestSlot },
	weeklySlot: QuestSlot?,
	-- Season 1's tier track (m17): XP and the highest tier paid.
	seasonTrack: { id: string, xp: number, tier: number },
	-- The exchange (Track C): items a player can list, the last listing ids
	-- whose sale coins were already paid (ExchangeMail), and purchases that
	-- took coins and are waiting for the ledger's answer.
	exchangeItems: { [string]: number },
	exchangeCredits: { string },
	exchangePending: { ExchangePurchase },
	streak: { count: number, lastDay: number?, lastGraceDay: number? },
}

export type ExchangePurchase = { listingId: string, purchaseId: string, item: string, qty: number, price: number }

export type QuestSlot = { id: string, progress: number, target: number, reward: number, claimed: boolean }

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
		appliedPatchIds = {},
		boughtCoins = 0,
		wrenchTier = 0,
		shieldTier = 0,
		prestigeCount = 0,
		wrenchWear = 0,
		markers = {},
		drills = 0,
		questDayKey = -1,
		questWeekKey = -1,
		dailySlots = {},
		streak = { count = 0 },
		seasonTrack = { id = "", xp = 0, tier = 0 },
		exchangeItems = {},
		exchangeCredits = {},
		exchangePending = {},
	}
end

-- Fills every field a later milestone added, the way ProfileStore's
-- Reconcile does for a stored profile: a missing key gets the template's
-- value (tables copied), a key that is present is left alone, nested
-- tables are filled the same way. Pure, so the frozen fixtures in
-- DataMigration.spec can prove every old profile shape loads complete.
-- An early build of the design pass, before its names matched the
-- progression and retention lessons, saved upgrades = { Wrench,
-- DroneShield } and prestige, and a quest board shaped quests = { day,
-- week, daily, weekly }. No tag writes those shapes, but a Studio save or
-- test place from that build can still hold one. This moves the old tiers
-- into wrenchTier, shieldTier and prestigeCount once (keeping the higher
-- number if both exist) and removes the old keys, and moves the board into
-- questDayKey, questWeekKey, dailySlots and weeklySlot. The board wins over
-- the empty fields Reconcile just filled, and the old key is removed, so it
-- moves once. Returns true when it moved anything. Safe to run on every load.
function DataMigration.renameDesignFields(data: { [string]: unknown }): boolean
	local moved = false
	local function take(newKey: string, old: unknown)
		if typeof(old) == "number" then
			local current = data[newKey]
			data[newKey] = math.max(if typeof(current) == "number" then current else 0, old)
			moved = true
		end
	end
	local upgrades = data.upgrades
	if typeof(upgrades) == "table" then
		local tiers = upgrades :: { [string]: unknown }
		take("wrenchTier", tiers.Wrench)
		take("shieldTier", tiers.DroneShield)
		data.upgrades = nil
		moved = true
	end
	if data.prestige ~= nil then
		take("prestigeCount", data.prestige)
		data.prestige = nil
		moved = true
	end
	local board = data.quests
	if board ~= nil then
		if typeof(board) == "table" then
			local old = board :: { [string]: unknown }
			local weekly = old.weekly
			data.questDayKey = old.day
			data.questWeekKey = old.week
			data.dailySlots = old.daily
			data.weeklySlot = if typeof(weekly) == "table" then (weekly :: { unknown })[1] else nil
		end
		data.quests = nil
		moved = true
	end
	return moved
end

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
	DataMigration.renameDesignFields(data)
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
