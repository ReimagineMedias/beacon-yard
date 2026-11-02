--!strict

-- DataService owns each player's coins while they are in this server.
-- Only the server changes a coin count. leaderstats is the display copy:
-- Roblox shows a folder with exactly that name in the player list, and
-- the client may read it but never decides anything from it. Nothing is
-- saved yet, so coins reset when you leave. A later milestone adds
-- DataStore saving to this same module.

local Players = game:GetService("Players")

export type Profile = {
	coins: number,
}

local DataService = {}

local profiles: { [Player]: Profile } = {}
local coinStats: { [Player]: IntValue } = {}

local function pushCoins(player: Player)
	local profile = profiles[player]
	local stat = coinStats[player]
	if profile and stat then
		stat.Value = profile.coins
	end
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

local function onPlayerAdded(player: Player)
	if profiles[player] ~= nil then
		return
	end
	local profile: Profile = { coins = 0 }
	profiles[player] = profile
	ensureLeaderstats(player, profile)
end

local function onPlayerRemoving(player: Player)
	profiles[player] = nil
	coinStats[player] = nil
end

function DataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function DataService.get(player: Player): Profile
	local profile = profiles[player]
	if not profile then
		error("No profile for " .. player.Name, 2)
	end
	return profile
end

function DataService.addCoins(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile then
		return 0
	end
	profile.coins += amount
	pushCoins(player)
	return profile.coins
end

return DataService
