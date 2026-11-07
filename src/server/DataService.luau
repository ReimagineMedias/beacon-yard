--!strict

-- Coins and the speed upgrade are server facts. Leaderstats are a
-- display copy the client may read and must not be the place that
-- decides a purchase. GetDataStore is inside pcall because Studio
-- throws when API access is off; that session keeps the table in
-- memory and warns once. Saves use UpdateAsync on leave and BindToClose.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

type Profile = Types.Profile

type StoredProfile = {
	coins: unknown,
	speedOwned: unknown,
	sessionJob: unknown,
	sessionAt: unknown,
}

type SavedRecord = {
	coins: number,
	speedOwned: boolean,
	sessionJob: string,
	sessionAt: number,
}

local DataService = {}

local profiles: { [Player]: Profile } = {}
local coinStats: { [Player]: IntValue } = {}
local loading: { [Player]: boolean } = {}
local savable: { [number]: boolean } = {}
local store: DataStore? = nil
local storeResolved = false
local warned = false
local LOCK_SECONDS = 45

local function warnOnce(message: string)
	if warned then
		return
	end
	warned = true
	warn(message)
end

local function blankProfile(): Profile
	return {
		coins = 0,
		speedOwned = false,
	}
end

local function getStore(): DataStore?
	if storeResolved then
		return store
	end
	storeResolved = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if not ok then
		store = nil
		warnOnce("DataStore unavailable (" .. tostring(result) .. "). Profiles stay in server memory for this session.")
		return nil
	end
	store = result :: DataStore
	return store
end

local function sessionOwner(record: StoredProfile): string?
	if typeof(record.sessionJob) == "string" then
		return record.sessionJob
	end
	return nil
end

local function sessionAge(record: StoredProfile): number?
	if typeof(record.sessionAt) == "number" then
		return record.sessionAt
	end
	return nil
end

local function lockHeld(record: StoredProfile): boolean
	local owner = sessionOwner(record)
	local at = sessionAge(record)
	return owner ~= nil and owner ~= "" and owner ~= game.JobId and at ~= nil and os.time() - at < LOCK_SECONDS
end

-- One UpdateAsync both loads and takes the session lock. A failed call
-- marks the key unsavable so a later leave cannot write zeros over a
-- real save. A lock younger than LOCK_SECONDS and owned by another
-- server is left untouched.
local function claim(userId: number): (Profile, boolean)
	local profile = blankProfile()
	local dataStore = getStore()
	if not dataStore then
		return profile, false
	end

	local owned = false
	local ok, err = pcall(function()
		dataStore:UpdateAsync(tostring(userId), function(previous: unknown): SavedRecord?
			-- A test sets this so the transform throws before any write.
			-- UpdateAsync then leaves the stored record untouched.
			if workspace:GetAttribute("TestDataStoreLoadError") == true then
				error("TestDataStoreLoadError")
			end
			local coins = 0
			local speedOwned = false
			if typeof(previous) == "table" then
				local record = previous :: StoredProfile
				local loadedCoins = record.coins
				if typeof(loadedCoins) == "number" and loadedCoins >= 0 and loadedCoins == loadedCoins then
					coins = math.floor(loadedCoins)
				end
				if typeof(record.speedOwned) == "boolean" then
					speedOwned = record.speedOwned
				end
				if lockHeld(record) then
					profile = { coins = coins, speedOwned = speedOwned }
					owned = false
					return nil
				end
			end
			profile = { coins = coins, speedOwned = speedOwned }
			owned = true
			return {
				coins = coins,
				speedOwned = speedOwned,
				sessionJob = game.JobId,
				sessionAt = os.time(),
			}
		end)
	end)
	if not ok then
		warn(
			"DataStore load failed for "
				.. tostring(userId)
				.. " ("
				.. tostring(err)
				.. "). This session will not write that key."
		)
		return blankProfile(), false
	end
	return profile, owned
end

local function pushCoins(player: Player)
	local profile = profiles[player]
	local stat = coinStats[player]
	if profile and stat then
		stat.Value = profile.coins
	end
end

local function saveUser(userId: number, profile: Profile, releaseLock: boolean): boolean
	if savable[userId] ~= true then
		return false
	end
	local dataStore = getStore()
	if not dataStore then
		return false
	end
	local snapshot: Profile = {
		coins = profile.coins,
		speedOwned = profile.speedOwned,
	}
	for attempt = 1, 4 do
		local ok, err = pcall(function()
			dataStore:UpdateAsync(tostring(userId), function(previous: unknown): SavedRecord?
				if typeof(previous) == "table" and lockHeld(previous :: StoredProfile) then
					return nil
				end
				return {
					coins = snapshot.coins,
					speedOwned = snapshot.speedOwned,
					sessionJob = if releaseLock then "" else game.JobId,
					sessionAt = if releaseLock then 0 else os.time(),
				}
			end)
		end)
		if ok then
			return true
		end
		warn(
			"DataStore save failed for "
				.. tostring(userId)
				.. " attempt "
				.. tostring(attempt)
				.. " ("
				.. tostring(err)
				.. ")."
		)
		if attempt < 4 then
			task.wait(1)
		end
	end
	return false
end

local function ensureLeaderstats(player: Player, profile: Profile)
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		existing:Destroy()
	end
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = profile.coins
	coins.Parent = leaderstats
	leaderstats.Parent = player
	coinStats[player] = coins
end

function DataService.applySpeed(player: Player)
	local profile = profiles[player]
	local character = player.Character
	if not profile or not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.WalkSpeed = if profile.speedOwned then Config.BOOST_SPEED else Config.WALK_SPEED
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
	if profiles[player] ~= nil or loading[player] == true then
		return
	end
	loading[player] = true
	local profile, owned = claim(player.UserId)
	savable[player.UserId] = owned
	-- A missing store already warned once inside getStore. This second
	-- warning is only for a real lock that another server still holds.
	if not owned and getStore() ~= nil then
		warn(
			"DataStore session for " .. tostring(player.UserId) .. " was not claimed. Coins this visit stay in memory."
		)
	end
	if player.Parent == nil then
		loading[player] = nil
		if owned then
			saveUser(player.UserId, profile, true)
		end
		savable[player.UserId] = nil
		return
	end
	profiles[player] = profile
	loading[player] = nil
	ensureLeaderstats(player, profile)
	bindCharacter(player)
end

local function waitProfile(player: Player): Profile?
	while loading[player] == true do
		if player.Parent == nil then
			return nil
		end
		task.wait()
	end
	return profiles[player]
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	saveUser(player.UserId, profile, true)
	savable[player.UserId] = nil
	profiles[player] = nil
	coinStats[player] = nil
end

function DataService.start()
	getStore()
	game:BindToClose(function()
		local pending: { { userId: number, profile: Profile } } = {}
		for player, profile in profiles do
			table.insert(pending, {
				userId = player.UserId,
				profile = {
					coins = profile.coins,
					speedOwned = profile.speedOwned,
				},
			})
		end
		for _, entry in pending do
			saveUser(entry.userId, entry.profile, true)
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function DataService.get(player: Player): Profile
	local profile = waitProfile(player)
	if not profile then
		error("No profile for " .. player.Name, 2)
	end
	return profile
end

function DataService.addCoins(player: Player, amount: number): number
	local profile = waitProfile(player)
	if not profile then
		return 0
	end
	profile.coins += amount
	pushCoins(player)
	return profile.coins
end

function DataService.trySpend(player: Player, amount: number): boolean
	local profile = waitProfile(player)
	if not profile or amount <= 0 or profile.coins < amount then
		return false
	end
	profile.coins -= amount
	pushCoins(player)
	return true
end

function DataService.save(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	return saveUser(player.UserId, profile, false)
end

function DataService.claimUser(userId: number): (Profile, boolean)
	return claim(userId)
end

function DataService.store(): DataStore?
	return getStore()
end

function DataService.setSpeedOwned(player: Player, owned: boolean)
	local profile = waitProfile(player)
	if not profile then
		return
	end
	profile.speedOwned = owned
end

return DataService
