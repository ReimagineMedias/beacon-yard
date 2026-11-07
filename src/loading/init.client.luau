--!strict
-- A loading ScreenGui in ReplicatedFirst covers the place until the
-- client has the world and the server's Remotes folder. The default
-- Roblox screen is removed so only Beacon Yard shows. Eight seconds
-- is the longest this waits.
-- https://create.roblox.com/docs/en-us/players/loading-screens

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TIMEOUT_SECONDS = 8

local player = Players.LocalPlayer
local deadline = os.clock() + TIMEOUT_SECONDS
local playerGui = player:WaitForChild("PlayerGui", TIMEOUT_SECONDS)

if playerGui == nil then
	ReplicatedFirst:RemoveDefaultLoadingScreen()
	return
end

local gui = Instance.new("ScreenGui")
gui.Name = "BeaconYardLoading"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local scaleModule = sharedFolder and sharedFolder:FindFirstChild("UiScale")
if scaleModule and scaleModule:IsA("ModuleScript") then
	local UiScale = require(scaleModule) :: { attach: (gui: ScreenGui) -> () }
	UiScale.attach(gui)
end

local frame = Instance.new("Frame")
frame.Name = "Backdrop"
frame.Size = UDim2.fromScale(1, 1)
frame.BackgroundColor3 = Color3.fromRGB(16, 20, 26)
frame.BorderSizePixel = 0
frame.Parent = gui

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Size = UDim2.fromScale(1, 1)
title.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
title.TextSize = 48
title.TextColor3 = Color3.fromRGB(236, 232, 214)
title.Text = "Beacon Yard"
title.Parent = frame

ReplicatedFirst:RemoveDefaultLoadingScreen()

while os.clock() < deadline do
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if game:IsLoaded() and remotes ~= nil then
		break
	end
	task.wait(0.05)
end

gui:Destroy()
