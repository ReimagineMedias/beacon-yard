--!strict

-- Coins and the speed upgrade are server facts. Leaderstats are a
-- display copy the client may read and must not be the place that
-- decides a purchase.
--
-- Up to m09 this file did the saving itself: UpdateAsync, a session lock
-- in the record, retries, BindToClose. From m10 that work belongs to
-- ProfileStore, a Wally package (ServerPackages/, from `wally install`).
-- StartSessionAsync loads a profile and locks it to this server; another
-- server that asks for the same key waits, then takes the lock over.
-- ProfileStore saves every few minutes, on EndSession, and on shutdown.
--
-- The record moved to a new DataStore, Config.PROFILE_STORE_NAME. The
-- first session for a player copies the old BeaconYard_v1 record across
-- once (DataMigration). In a place without DataStore access ProfileStore
-- switches to an in-memory mock by itself, and this module warns once.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(script.Parent.Remotes)
local DataMigration = require(script.Parent.DataMigration)
local PlayerState = require(script.Parent.PlayerState)
local ProfilePatches = require(script.Parent.ProfilePatches)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CoinSplit = require(Shared:WaitForChild("CoinSplit"))
local SharedSignal = require(Shared:WaitForChild("Signal"))
local ExchangeMail = require(Shared:WaitForChild("ExchangeMail"))

type ProfileData = DataMigration.ProfileData

-- The parts of ProfileStore this game uses. The package is not strict
-- Luau, so these types describe it for the rest of this file.
type Connection = {
	Disconnect: (self: Connection) -> (),
}
type Signal = {
	Connect: (self: Signal, listener: (...unknown) -> ()) -> Connection,
}
export type StoreProfile = {
	Data: ProfileData,
	IsActive: (self: StoreProfile) -> boolean,
	Reconcile: (self: StoreProfile) -> (),
	AddUserId: (self: StoreProfile, userId: number) -> (),
	Save: (self: StoreProfile) -> (),
	EndSession: (self: StoreProfile) -> (),
	OnSessionEnd: Signal,
	OnAfterSave: Signal,
}
export type PlayerStore = {
	StartSessionAsync: (self: PlayerStore, key: string, params: { Cancel: () -> boolean }?) -> StoreProfile?,
	GetAsync: (self: PlayerStore, key: string) -> StoreProfile?,
	RemoveAsync: (self: PlayerStore, key: string) -> boolean,
	Mock: PlayerStore,
}
type ProfileStoreModule = {
	New: (storeName: string, template: ProfileData) -> PlayerStore,
	DataStoreState: string,
}

local packages = ServerScriptService:WaitForChild("ServerPackages")
local ProfileStore = require(packages:WaitForChild("ProfileStore")) :: ProfileStoreModule

local SAVE_WAIT_SECONDS = 10

local DataService = {}
DataService.deps = { "PlayerState", "Remotes" }

-- Fires (player, reason, coins) for each profile patch applied at load.
-- Analytics listens and logs profile_patch_applied; DataService cannot
-- require Analytics (Analytics requires DataService).
DataService.patchApplied = SharedSignal.new() :: SharedSignal.Signal<Player, string, number>

local playerStore = ProfileStore.New(Config.PROFILE_STORE_NAME, DataMigration.template())

local sessions: { [Player]: StoreProfile } = {}
local memoryOnly: { [Player]: ProfileData } = {}
local coinStats: { [Player]: IntValue } = {}
local loading: { [Player]: boolean } = {}
local receiptStore: DataStore? = nil
local mailStore: DataStore? = nil
local warned = false

local function warnOnce(message: string)
	if warned then
		return
	end
	warned = true
	warn(message)
end

local function profileKey(userId: number): string
	return "Player_" .. tostring(userId)
end

-- The patch list of one player in Config.PATCH_STORE_NAME.
local function patchKey(userId: number): string
	return "u_" .. tostring(userId)
end

-- ProfileStore checks DataStore access in the background when the server
-- starts. NotReady means it has not finished yet.
local function hasAccess(): boolean
	local deadline = os.clock() + 10
	while ProfileStore.DataStoreState == "NotReady" and os.clock() < deadline do
		task.wait(0.1)
	end
	return ProfileStore.DataStoreState == "Access"
end

local function dataOf(player: Player): ProfileData?
	local session = sessions[player]
	if session ~= nil then
		return session.Data
	end
	return memoryOnly[player]
end

local function pushCoins(player: Player)
	local data = dataOf(player)
	local stat = coinStats[player]
	if data and stat then
		stat.Value = data.coins
	end
	if data then
		-- Whatever changed the coins, bought coins never exceed them.
		data.boughtCoins = CoinSplit.clamp(data.coins, data.boughtCoins)
		PlayerState.set(player, "coins", data.coins)
		PlayerState.set(player, "boughtCoins", data.boughtCoins)
	end
end

-- The BeaconYard_v1 record from m09 and earlier, read once per player.
-- A failed read leaves legacyImported false and the next session tries
-- again.
local function importLegacy(player: Player, data: ProfileData)
	if data.legacyImported or not hasAccess() then
		return
	end
	local ok, raw = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME):GetAsync(tostring(player.UserId))
	end)
	if not ok then
		warn("DataStore legacy read failed for " .. tostring(player.UserId) .. " (" .. tostring(raw) .. ").")
		return
	end
	DataMigration.apply(data, raw)
end

-- Profile patches (m17, ProfilePatches): coin repairs an operator stored
-- for this player in Config.PATCH_STORE_NAME (key u_<userId>, a list).
-- Applies the ones this profile has not applied yet and returns whether it
-- applied any. The store is cleared later, by clearPatches, once the
-- profile holding the applied ids is saved.
local function applyPatches(player: Player, data: ProfileData): boolean
	if not hasAccess() then
		return false
	end
	local ok, stored = pcall(function()
		return DataStoreService:GetDataStore(Config.PATCH_STORE_NAME):GetAsync(patchKey(player.UserId))
	end)
	if not ok then
		warn("Profile patch read failed for " .. tostring(player.UserId) .. " (" .. tostring(stored) .. ").")
		return false
	end
	if typeof(stored) ~= "table" then
		return false
	end
	local applied = false
	for _, patch in ProfilePatches.pending(stored :: { unknown }, data.appliedPatchIds) do
		if ProfilePatches.apply(data, patch) then
			applied = true
			DataService.patchApplied:Fire(player, patch.reason, patch.coins)
		end
	end
	return applied
end

-- Removes from the player's patch list every patch whose id the profile
-- now records as applied. UpdateAsync sees the newest list, so a patch an
-- operator wrote a moment ago stays. Junk entries stay too: nothing here
-- deletes data it did not apply.
local function clearPatches(player: Player, data: ProfileData)
	local ok, err = pcall(function()
		DataStoreService:GetDataStore(Config.PATCH_STORE_NAME)
			:UpdateAsync(patchKey(player.UserId), function(old: unknown): { unknown }?
				if typeof(old) ~= "table" then
					return nil
				end
				local keep: { unknown } = {}
				for _, raw in old :: { unknown } do
					local patch = ProfilePatches.read(raw)
					if patch == nil or table.find(data.appliedPatchIds, patch.id) == nil then
						table.insert(keep, raw)
					end
				end
				if #keep == #(old :: { unknown }) then
					return nil
				end
				return keep
			end)
	end)
	if not ok then
		-- Harmless: the ids are in the profile, so the next load skips them.
		warn("Profile patch clear failed for " .. tostring(player.UserId) .. " (" .. tostring(err) .. ").")
	end
end

local function ensureLeaderstats(player: Player, data: ProfileData)
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		existing:Destroy()
	end
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.coins
	coins.Parent = leaderstats
	leaderstats.Parent = player
	coinStats[player] = coins
	PlayerState.set(player, "coins", data.coins)
	PlayerState.set(player, "boughtCoins", data.boughtCoins)
	PlayerState.set(player, "speedOwned", data.speedOwned)
	DataService.syncState(player)
	-- The profile is in: the client gets its first snapshot (m15).
	PlayerState.sendSnapshot(player)
end

function DataService.applySpeed(player: Player)
	local data = dataOf(player)
	local character = player.Character
	if not data or not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	-- PassService sets SpeedPass on the server after it checks ownership.
	local passBonus = if player:GetAttribute("SpeedPass") == true then Config.PASS_SPEED_BONUS else 0
	humanoid.WalkSpeed = (if data.speedOwned then Config.BOOST_SPEED else Config.WALK_SPEED) + passBonus
end

local function bindCharacter(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 5)
		if humanoid and humanoid:IsA("Humanoid") then
			local shield = character:FindFirstChildOfClass("ForceField")
			if shield then
				shield:Destroy()
			end
			DataService.applySpeed(player)
			humanoid.Died:Connect(function()
				Remotes.fireClient("Feedback", player, "toast", "Down. The drill keeps going.")
			end)
		end
		task.defer(function()
			local lateShield = character:FindFirstChildOfClass("ForceField")
			if lateShield then
				lateShield:Destroy()
			end
			DataService.applySpeed(player)
		end)
	end)
	if player.Character then
		DataService.applySpeed(player)
	end
end

local function onPlayerAdded(player: Player)
	if dataOf(player) ~= nil or loading[player] == true then
		return
	end
	loading[player] = true
	if not hasAccess() then
		warnOnce(
			"DataStore unavailable (ProfileStore state "
				.. ProfileStore.DataStoreState
				.. "). Profiles stay in server memory for this session."
		)
	end

	-- Waits while another server still holds this key. Cancel stops the
	-- wait if the player leaves first.
	local session = playerStore:StartSessionAsync(profileKey(player.UserId), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if session == nil then
		loading[player] = nil
		if player.Parent ~= Players then
			return
		end
		-- No session means no lock, so nothing this visit may be saved.
		warn(
			"DataStore session for " .. tostring(player.UserId) .. " was not started. Coins this visit stay in memory."
		)
		local fallback = DataMigration.template()
		memoryOnly[player] = fallback
		ensureLeaderstats(player, fallback)
		bindCharacter(player)
		return
	end

	session:AddUserId(player.UserId)
	session:Reconcile()
	-- Profiles saved by the m16-design-pass tag used older field names.
	DataMigration.renameDesignFields((session.Data :: unknown) :: { [string]: unknown })
	session.OnSessionEnd:Connect(function()
		sessions[player] = nil
		coinStats[player] = nil
		-- Another server took the lock, or the server is closing.
		if player.Parent == Players then
			player:Kick("Your profile was opened on another server. Rejoin to keep playing.")
		end
	end)

	if player.Parent ~= Players then
		loading[player] = nil
		session:EndSession()
		return
	end

	importLegacy(player, session.Data)
	local patched = applyPatches(player, session.Data)
	sessions[player] = session
	loading[player] = nil
	ensureLeaderstats(player, session.Data)
	bindCharacter(player)
	if patched then
		-- Clear the store only after a save holds the applied ids. If the
		-- save fails, the patch stays and the next load skips or applies it.
		task.spawn(function()
			if DataService.save(player) then
				clearPatches(player, session.Data)
			end
		end)
	end
	-- Sales made while the player was away are paid now (Track C).
	task.spawn(DataService.applyExchangeMail, player)
end

local function waitProfile(player: Player): ProfileData?
	while loading[player] == true do
		if player.Parent == nil then
			return nil
		end
		task.wait()
	end
	return dataOf(player)
end

local function onPlayerRemoving(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	memoryOnly[player] = nil
	coinStats[player] = nil
	if session ~= nil then
		session:EndSession()
	end
end

function DataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function DataService.get(player: Player): ProfileData
	local data = waitProfile(player)
	if not data then
		error("No profile for " .. player.Name, 2)
	end
	return data
end

-- The profile, or nil when the player has none or left while it loaded.
-- Unlike get, it never errors, so a receipt handler can answer
-- NotProcessedYet instead.
function DataService.tryGet(player: Player): ProfileData?
	return waitProfile(player)
end

-- Copies the design-pass fields (m16) from the profile into PlayerState,
-- after a service changed them: upgrade tiers, rebuilds, drills, the
-- onboarding step and the streak. Coins and boughtCoins have their own
-- path (pushCoins).
function DataService.syncState(player: Player)
	local data = dataOf(player)
	if data == nil then
		return
	end
	PlayerState.set(player, "wrenchTier", data.wrenchTier)
	PlayerState.set(player, "shieldTier", data.shieldTier)
	PlayerState.set(player, "prestigeCount", data.prestigeCount)
	PlayerState.set(player, "wrenchWear", data.wrenchWear)
	PlayerState.set(player, "speedOwned", data.speedOwned)
	PlayerState.set(player, "drills", data.drills)
	PlayerState.set(player, "onboardingStep", data.onboardingStep)
	PlayerState.set(player, "streak", data.streak.count)
end

-- Copies data.coins to the Coins leaderstat after code outside this
-- module changed the profile directly (ReceiptRules.applyReceipt). It also
-- clamps boughtCoins to the balance and replicates it.
function DataService.syncCoins(player: Player)
	pushCoins(player)
end

function DataService.addCoins(player: Player, amount: number): number
	local data = waitProfile(player)
	if not data then
		return 0
	end
	data.coins += amount
	pushCoins(player)
	return data.coins
end

function DataService.trySpend(player: Player, amount: number): boolean
	local data = waitProfile(player)
	if not data then
		return false
	end
	-- Earned coins go first, so bought coins last (CoinSplit).
	local coins, bought = CoinSplit.spend(data.coins, data.boughtCoins, amount)
	if coins == nil or bought == nil then
		return false
	end
	data.coins = coins
	data.boughtCoins = bought
	pushCoins(player)
	return true
end

function DataService.setSpeedOwned(player: Player, owned: boolean)
	local data = waitProfile(player)
	if not data then
		return
	end
	data.speedOwned = owned
	PlayerState.set(player, "speedOwned", owned)
end

-- Saves now and waits for ProfileStore to confirm the write. Returns
-- false without a session, without DataStore access, or on a timeout.
function DataService.save(player: Player): boolean
	local session = sessions[player]
	if session == nil or not session:IsActive() or not hasAccess() then
		return false
	end
	local saved = false
	local connection = session.OnAfterSave:Connect(function()
		saved = true
	end)
	session:Save()
	local deadline = os.clock() + SAVE_WAIT_SECONDS
	while not saved and os.clock() < deadline do
		task.wait(0.1)
	end
	connection:Disconnect()
	return saved
end

-- The stored copy of a player's profile, read without a session. Nil
-- when there is no DataStore access or no record.
function DataService.readSaved(userId: number): ProfileData?
	if not hasAccess() then
		return nil
	end
	local ok, profile = pcall(function()
		return playerStore:GetAsync(profileKey(userId))
	end)
	if not ok or profile == nil then
		return nil
	end
	return profile.Data
end

local function mailbox(): DataStore?
	if mailStore ~= nil then
		return mailStore
	end
	if not hasAccess() then
		return nil
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.EXCHANGE_MAIL_NAME)
	end)
	if ok then
		mailStore = result
	end
	return mailStore
end

-- Pays the sale coins waiting in the player's mailbox key (the exchange
-- ledger writes { [listingId] = coins } there) and returns how many coins
-- that was. The profile is the receipt: the coins and the paid listing ids
-- change in the same step, so an entry that is read again (another server,
-- a retried settle, a crash before the mailbox was cleaned) pays nothing
-- the second time. Only then are the paid entries removed from the mailbox.
function DataService.applyExchangeMail(player: Player): number
	local data = sessions[player] and sessions[player].Data
	local store = mailbox()
	if data == nil or store == nil then
		return 0
	end
	local key = tostring(player.UserId)
	local ok, mail = pcall(function()
		return store:GetAsync(key)
	end)
	if not ok then
		warn("[Exchange] mailbox read failed for " .. key .. " (" .. tostring(mail) .. ")")
		return 0
	end
	-- No yield between collect and remember: two readers cannot both pay.
	local ids, coins = ExchangeMail.collect(mail, data.exchangeCredits)
	if #ids == 0 then
		return 0
	end
	ExchangeMail.remember(data.exchangeCredits, ids)
	data.coins += coins
	pushCoins(player)
	Remotes.fireClient("Feedback", player, "toast", string.format("+%d coins from the exchange", coins))
	task.spawn(function()
		local cleaned, why = pcall(function()
			store:UpdateAsync(key, function(old: unknown): unknown
				return ExchangeMail.without(old, data.exchangeCredits)
			end)
		end)
		if not cleaned then
			warn("[Exchange] mailbox cleanup failed for " .. key .. " (" .. tostring(why) .. ")")
		end
	end)
	return coins
end

-- The old BeaconYard_v1 DataStore. Receipts from m12 to m13 live in it as
-- r_<purchaseId> rows, which MonetizationService still reads once for a
-- purchase it cannot find in the profile. New receipts are saved inside
-- the profile (recentPurchaseIds). Nil without DataStore access.
function DataService.store(): DataStore?
	if receiptStore ~= nil then
		return receiptStore
	end
	if not hasAccess() then
		return nil
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if ok then
		receiptStore = result
	end
	return receiptStore
end

-- The ProfileStore object, for the tests. Its Mock field is a copy of the
-- same store that never touches a real DataStore.
function DataService.profileStore(): PlayerStore
	return playerStore
end

return DataService
