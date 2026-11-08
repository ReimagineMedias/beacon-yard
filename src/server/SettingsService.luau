--!strict

-- Accessibility options live on the Player as attributes: ReducedMotion
-- and LargeText. The server writes them, so they replicate to that
-- player's client and any script can read them. A client sets one by
-- firing SetSetting with a name and a boolean. Anything else is dropped,
-- and a client that fires faster than every 0.1 seconds is ignored.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Remotes)

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

type SettingName = Types.SettingName

local SETTINGS: { SettingName } = { "ReducedMotion", "LargeText" }
local MIN_GAP_SECONDS = 0.1

local SettingsService = {}

local started = false
local lastChange: { [Player]: number } = {}

local function parseName(value: unknown): SettingName?
	if value == "ReducedMotion" then
		return "ReducedMotion"
	elseif value == "LargeText" then
		return "LargeText"
	end
	return nil
end

-- Returns true when the attribute was written.
function SettingsService.set(player: Player, name: unknown, value: unknown): boolean
	local setting = parseName(name)
	if setting == nil or typeof(value) ~= "boolean" then
		return false
	end
	player:SetAttribute(setting, value)
	return true
end

local function onPlayerAdded(player: Player)
	for _, setting in SETTINGS do
		if typeof(player:GetAttribute(setting)) ~= "boolean" then
			player:SetAttribute(setting, false)
		end
	end
end

function SettingsService.start()
	if started then
		return
	end
	started = true

	Remotes.get("SetSetting").OnServerEvent:Connect(function(player: Player, name: unknown, value: unknown)
		local now = os.clock()
		local previous = lastChange[player]
		if previous ~= nil and now - previous < MIN_GAP_SECONDS then
			return
		end
		lastChange[player] = now
		SettingsService.set(player, name, value)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastChange[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return SettingsService
