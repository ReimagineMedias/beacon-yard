--!strict

-- Two player options: ReducedMotion and LargeText. Each one is a boolean
-- attribute on the Player. The server sets it (SettingsService), so it
-- replicates to this client and lasts until the player leaves. This
-- module reads the attributes, asks the server to change them, and keeps
-- every registered text at the right size.
--
-- Roblox has its own settings too. GuiService.ReducedMotionEnabled is
-- the player's Reduce Motion toggle, so it seeds ReducedMotion on join.
-- Roblox already grows text for its own Text Size setting, so LargeText
-- starts off and only adds to that.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local configModule = sharedFolder:WaitForChild("Config")
if not configModule:IsA("ModuleScript") then
	error("Shared.Config is not a ModuleScript")
end
local Config = require(configModule) :: {
	LARGE_TEXT_SCALE: number,
}
local Types = require(sharedFolder:WaitForChild("Types"))

type SettingName = Types.SettingName

type SizedText = {
	object: TextLabel | TextButton,
	baseSize: number,
}

local Accessibility = {}

local texts: { SizedText } = {}
local listeners: { () -> () } = {}
local started = false

local function localPlayer(): Player
	local player = Players.LocalPlayer
	if player == nil then
		error("Accessibility must run on the client")
	end
	return player
end

local function flag(name: SettingName): boolean
	return localPlayer():GetAttribute(name) == true
end

function Accessibility.reducedMotion(): boolean
	return flag("ReducedMotion")
end

function Accessibility.largeText(): boolean
	return flag("LargeText")
end

function Accessibility.textScale(): number
	return if flag("LargeText") then Config.LARGE_TEXT_SCALE else 1
end

local function applyText(entry: SizedText)
	-- A TextButton has the same TextSize as a TextLabel.
	(entry.object :: TextLabel).TextSize = math.floor(entry.baseSize * Accessibility.textScale() + 0.5)
end

-- Registers a label or button. Its TextSize becomes baseSize, scaled up
-- while LargeText is on.
function Accessibility.text(object: TextLabel | TextButton, baseSize: number)
	local entry = { object = object, baseSize = baseSize }
	table.insert(texts, entry)
	applyText(entry)
	object.Destroying:Connect(function()
		local index = table.find(texts, entry)
		if index then
			table.remove(texts, index)
		end
	end)
end

-- Runs callback now and after every change to either option. Returns a
-- function that stops it, which a React effect hands back as its cleanup.
function Accessibility.onChanged(callback: () -> ()): () -> ()
	table.insert(listeners, callback)
	callback()
	return function()
		local index = table.find(listeners, callback)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- A request, like every remote. The server checks the name and the value.
function Accessibility.request(name: SettingName, value: boolean)
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local remote = folder:WaitForChild("SetSetting")
	if remote:IsA("RemoteEvent") then
		remote:FireServer(name, value)
	end
end

function Accessibility.start()
	if started then
		return
	end
	started = true
	local player = localPlayer()

	local function changed()
		for _, entry in texts do
			applyText(entry)
		end
		for _, callback in listeners do
			task.spawn(callback)
		end
	end
	player:GetAttributeChangedSignal("ReducedMotion"):Connect(changed)
	player:GetAttributeChangedSignal("LargeText"):Connect(changed)

	-- Seed from the Roblox setting once. Only a true is sent, so a player
	-- who turned the option off in this session is not overridden.
	local ok, roblox = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	if ok and roblox == true and player:GetAttribute("ReducedMotion") ~= true then
		Accessibility.request("ReducedMotion", true)
	end
end

return Accessibility
