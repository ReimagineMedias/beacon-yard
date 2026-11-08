--!strict

-- The HUD is local. It copies coins from leaderstats, which the server
-- writes, and it does not decide the round. Remaining time is endsAt
-- minus workspace:GetServerTimeNow(), refreshed about ten times a
-- second, so every client reads the same server clock. Anything can
-- arrive on a remote, so the HUD checks each payload before it uses it.
-- Toast text arrives on a client-only BindableEvent that SoundClient
-- fires for each Feedback. ResetOnSpawn is false because a
-- StarterPlayerScripts LocalScript does not re-run when the character
-- respawns. Every text registers with Accessibility, so Larger text
-- grows it, and the panel sizes itself to fit what it holds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local UiScale = require(sharedFolder:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}

local Accessibility = require(script.Parent.Accessibility)

local MAX_TOASTS = 4

local typesModule = sharedFolder:WaitForChild("Types")
if not typesModule:IsA("ModuleScript") then
	error("Shared.Types is not a ModuleScript")
end
local Types = require(typesModule)

type RoundPhase = Types.RoundPhase

local Hud = {}

local function boldFont(): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
end

local function toastBindable(): BindableEvent
	local folder = ReplicatedStorage:FindFirstChild("ClientBindables")
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = "ClientBindables"
		created.Parent = ReplicatedStorage
		folder = created
	end

	local existing = folder:FindFirstChild("Toast")
	if existing ~= nil then
		if existing:IsA("BindableEvent") then
			return existing
		end
		existing:Destroy()
	end

	local created = Instance.new("BindableEvent")
	created.Name = "Toast"
	created.Parent = folder
	return created
end

local function remoteEvent(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local child = folder:WaitForChild(name)
	if not child:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return child
end

local function corner(parent: Instance, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

local function parsePhase(value: unknown): RoundPhase?
	if value == "Idle" then
		return "Idle"
	elseif value == "Active" then
		return "Active"
	elseif value == "Cooldown" then
		return "Cooldown"
	end
	return nil
end

function Hud.start()
	toastBindable()

	local player = Players.LocalPlayer
	if player == nil then
		error("Hud must run on the client")
	end

	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 10
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.IgnoreGuiInset = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Position = UDim2.fromOffset(16, 16)
	panel.Size = UDim2.fromOffset(460, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	panel.Parent = screen
	corner(panel, 10)

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Color3.fromRGB(232, 184, 74)
	panelStroke.Thickness = 1.5
	panelStroke.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = panel

	local function stat(name: string, order: number): TextLabel
		local widget = Instance.new("TextLabel")
		widget.Name = name
		widget.BackgroundTransparency = 1
		widget.BorderSizePixel = 0
		widget.Size = UDim2.new(1, 0, 0, 26)
		widget.AutomaticSize = Enum.AutomaticSize.Y
		widget.FontFace = boldFont()
		widget.TextXAlignment = Enum.TextXAlignment.Left
		widget.TextYAlignment = Enum.TextYAlignment.Center
		widget.TextColor3 = Color3.fromRGB(245, 247, 250)
		widget.Text = ""
		widget.LayoutOrder = order
		widget.Parent = panel
		Accessibility.text(widget, 22)
		return widget
	end

	local coinsLabel = stat("Coins", 1)
	local phaseLabel = stat("Phase", 2)
	coinsLabel.Text = "Coins  0"
	phaseLabel.Text = "Idle"

	local objectiveLabel = Instance.new("TextLabel")
	objectiveLabel.Name = "Objective"
	objectiveLabel.BackgroundTransparency = 1
	objectiveLabel.BorderSizePixel = 0
	objectiveLabel.Size = UDim2.new(1, 0, 0, 52)
	objectiveLabel.AutomaticSize = Enum.AutomaticSize.Y
	objectiveLabel.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
	objectiveLabel.TextWrapped = true
	objectiveLabel.TextXAlignment = Enum.TextXAlignment.Left
	objectiveLabel.TextYAlignment = Enum.TextYAlignment.Top
	objectiveLabel.TextColor3 = Color3.fromRGB(232, 214, 170)
	objectiveLabel.Text = "Go to the beacon and hold E to start the drill"
	objectiveLabel.LayoutOrder = 3
	objectiveLabel.Parent = panel
	Accessibility.text(objectiveLabel, 16)

	local toasts = Instance.new("Frame")
	toasts.Name = "Toasts"
	toasts.AnchorPoint = Vector2.new(0.5, 1)
	toasts.Position = UDim2.new(0.5, 0, 1, -20)
	toasts.Size = UDim2.fromOffset(460, 170)
	toasts.BackgroundTransparency = 1
	toasts.BorderSizePixel = 0
	toasts.Parent = screen

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.Parent = toasts

	local toastRows: { TextLabel } = {}
	for index = 1, MAX_TOASTS do
		local row = Instance.new("TextLabel")
		row.Name = "Toast" .. tostring(index)
		row.LayoutOrder = index
		row.Size = UDim2.new(1, 0, 0, 32)
		row.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
		row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		row.FontFace = boldFont()
		row.TextColor3 = Color3.fromRGB(245, 247, 250)
		row.TextXAlignment = Enum.TextXAlignment.Center
		row.TextTruncate = Enum.TextTruncate.AtEnd
		row.Visible = false
		row.Text = ""
		row.Parent = toasts
		Accessibility.text(row, 18)
		corner(row, 8)
		toastRows[index] = row
	end

	UiScale.attach(screen)
	screen.Parent = playerGui

	local messages: { string } = {}

	local function renderToasts()
		for index, row in toastRows do
			local message = messages[index]
			if message == nil then
				row.Text = ""
				row.Visible = false
			else
				row.Text = message
				row.Visible = true
			end
		end
	end

	-- The newest message goes on top. Anything that is not a non-empty
	-- string is dropped.
	local function addToast(message: unknown)
		if typeof(message) ~= "string" or message == "" then
			return
		end
		table.insert(messages, 1, message)
		while #messages > MAX_TOASTS do
			table.remove(messages)
		end
		renderToasts()
	end

	local toast = toastBindable()
	toast.Event:Connect(function(...: unknown)
		local values: { unknown } = { ... }
		addToast(values[1])
	end)

	local phase: RoundPhase = "Idle"
	local endsAt = 0

	local IDLE_OBJECTIVE = "Go to the beacon and hold E to start the drill"
	local ACTIVE_OBJECTIVE = "Survive and collect coins, swing the wrench at the drone"

	local function renderClock()
		local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
		if phase == "Active" then
			phaseLabel.Text = string.format("Active  %.1fs", remaining)
			objectiveLabel.Text = ACTIVE_OBJECTIVE
		elseif phase == "Cooldown" then
			phaseLabel.Text = "Cooldown"
			objectiveLabel.Text = string.format("Next drill in %ds", math.max(0, math.ceil(remaining)))
		else
			phaseLabel.Text = "Idle"
			objectiveLabel.Text = IDLE_OBJECTIVE
		end
	end

	local roundState = remoteEvent("RoundState")
	roundState.OnClientEvent:Connect(function(...: unknown)
		local values: { unknown } = { ... }
		local nextPhase = parsePhase(values[1])
		local nextEndsAt = values[2]
		if nextPhase == nil or typeof(nextEndsAt) ~= "number" then
			return
		end
		phase = nextPhase
		endsAt = nextEndsAt
		renderClock()
	end)

	task.spawn(function()
		while screen.Parent ~= nil do
			renderClock()
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		local function findChild(parent: Instance, name: string): Instance?
			local deadline = os.clock() + 15
			while os.clock() < deadline do
				local child = parent:FindFirstChild(name)
				if child then
					return child
				end
				task.wait(0.1)
			end
			return parent:FindFirstChild(name)
		end

		local leaderstats = findChild(player, "leaderstats")
		if leaderstats == nil then
			warn("[BeaconHud] leaderstats did not arrive")
			return
		end
		local coins = findChild(leaderstats, "Coins")
		if coins == nil then
			warn("[BeaconHud] leaderstats.Coins did not arrive")
			return
		end
		if not coins:IsA("IntValue") then
			warn("[BeaconHud] leaderstats.Coins is not an IntValue")
			return
		end

		local function showCoins()
			coinsLabel.Text = string.format("Coins  %d", coins.Value)
		end

		showCoins()
		coins:GetPropertyChangedSignal("Value"):Connect(showCoins)
	end)

	-- First join only. This LocalScript does not re-run on respawn.
	local tutorial = {
		"Welcome to Beacon Yard.",
		"Walk onto a yellow pad to pick up 5 coins.",
		"Go to the beacon and hold E to start the drill.",
		"Press F to swing the wrench. The shop sells Speed, Shield, and a coin pack.",
		"Press P for settings: reduced motion and larger text.",
	}
	task.spawn(function()
		task.wait(1.5)
		for _, line in tutorial do
			if screen.Parent == nil then
				return
			end
			toast:Fire(line)
			task.wait(3.2)
		end
	end)
end

return Hud
