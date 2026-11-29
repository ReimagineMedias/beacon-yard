--!strict

-- The progress panel (m16): upgrades, the Rebuild and the season track in
-- one place. J on a keyboard, D-pad right on a gamepad, or the Progress
-- button on a phone opens and closes it. Everything it shows comes from
-- the Store (PlayerState), and every button is a request the server
-- checks: Upgrade ("Wrench", "DroneShield", "Rebuild"). The panel redraws
-- when the state changes. The quest board and the streak live in
-- QuestGui, so the board is never shown twice.
--
-- The Rebuild button does not fire at once. It opens a confirm view in
-- the same panel that lists what resets and what stays (coins bought with
-- Robux always stay), with "Rebuild" and "Cancel". Nothing reaches the
-- server until the player presses "Rebuild". On a gamepad Cancel is the
-- selected button, so a stray press never rebuilds.
--
-- Tier prices come from the same EconomyModel.upgradeCost the server
-- charges, so the label and the charge cannot disagree.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local Controls = require(script.Parent.Controls)
local Store = require(script.Parent.Store)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local EconomyModel = require(Shared:WaitForChild("EconomyModel"))
local Types = require(Shared:WaitForChild("Types"))
local UiScale = require(Shared:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}

local GOLD = Color3.fromRGB(232, 184, 74)
local INK = Color3.fromRGB(245, 247, 250)
local DIM = Color3.fromRGB(160, 166, 176)
local READY = Color3.fromRGB(28, 122, 78)
local IDLE = Color3.fromRGB(48, 52, 60)

local ProgressGui = {}

local function boldFont(): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
end

local function corner(parent: Instance, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

local function remote(name: string): RemoteEvent
	local found = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	if not found:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return found
end

local function label(
	parent: Instance,
	name: string,
	text: string,
	size: number,
	color: Color3,
	order: number
): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Size = UDim2.fromScale(1, 0)
	item.AutomaticSize = Enum.AutomaticSize.Y
	item.FontFace = boldFont()
	item.TextColor3 = color
	item.TextWrapped = true
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Text = text
	item.LayoutOrder = order
	item.Parent = parent
	Accessibility.text(item, size)
	return item
end

local function button(
	parent: Instance,
	name: string,
	text: string,
	ready: boolean,
	order: number,
	onPress: () -> ()
): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.Size = UDim2.fromScale(1, 0)
	item.AutomaticSize = Enum.AutomaticSize.Y
	item.BorderSizePixel = 0
	item.AutoButtonColor = ready
	item.Selectable = true
	item.FontFace = boldFont()
	item.TextColor3 = if ready then INK else DIM
	item.TextWrapped = true
	item.BackgroundColor3 = if ready then READY else IDLE
	item.Text = text
	item.LayoutOrder = order
	item.Parent = parent
	corner(item, 8)
	local inner = Instance.new("UIPadding")
	inner.PaddingTop = UDim.new(0, 8)
	inner.PaddingBottom = UDim.new(0, 8)
	inner.Parent = item
	Accessibility.text(item, 16)
	item.Activated:Connect(onPress)
	return item
end

-- The text of one upgrade button, from the tier and the curve.
function ProgressGui.upgradeText(track: "Wrench" | "DroneShield", tier: number): (string, number?)
	local row = Content.upgrade(track)
	if tier >= row.maxTier then
		return string.format("%s  tier %d/%d  (top)", row.label, tier, row.maxTier), nil
	end
	local cost = EconomyModel.upgradeCost(row, tier + 1)
	return string.format("%s  tier %d/%d  next %d coins", row.label, tier, row.maxTier, cost), cost
end

function ProgressGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("ProgressGui must run on the client")
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconProgress"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 25
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 16, 0.5, 0)
	panel.Size = UDim2.fromOffset(340, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = screen
	corner(panel, 10)

	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 1.5
	stroke.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	-- Everything below the title is rebuilt on each change.
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.LayoutOrder = 2
	body.Parent = panel
	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Padding = UDim.new(0, 6)
	bodyLayout.Parent = body

	label(panel, "Title", "Yard progress", 22, INK, 1)

	local upgrade = remote("Upgrade")
	local shopBuy = remote("ShopBuy")
	local firstButton: TextButton? = nil
	local confirming = false
	local render: (state: Types.PlayerStateData) -> ()

	-- The confirm view: what resets, what stays, and the two buttons.
	local function renderConfirm(state: Types.PlayerStateData, nextOrder: () -> number)
		local rebuild = Content.prestige("Rebuild")
		label(body, "ConfirmTitle", "Rebuild the yard?", 20, GOLD, nextOrder())
		label(body, "ResetsTitle", "Resets", 16, INK, nextOrder())
		local resets = {
			string.format("%d earned coins", state.coins - state.boughtCoins),
			string.format("Wrench tier %d", state.wrenchTier),
			string.format("Shield tier %d", state.shieldTier),
			"Speed upgrade",
		}
		label(body, "Resets", "- " .. table.concat(resets, "\n- "), 15, DIM, nextOrder())
		label(body, "StaysTitle", "Stays", 16, INK, nextOrder())
		local stays: { string } = {}
		if state.boughtCoins > 0 then
			table.insert(stays, string.format("%d coins you bought with Robux stay", state.boughtCoins))
		end
		table.insert(stays, "Speed Pass")
		table.insert(stays, "Quests and streak")
		table.insert(
			stays,
			string.format(
				"Rebuilds count %d (+%d%% pickups)",
				state.prestigeCount + 1,
				rebuild.coinBonusPercent * (state.prestigeCount + 1)
			)
		)
		label(body, "Stays", "- " .. table.concat(stays, "\n- "), 15, DIM, nextOrder())
		button(body, "ConfirmRebuild", "Rebuild", true, nextOrder(), function()
			confirming = false
			shopBuy:FireServer("Rebuild")
			render(Store.view())
		end)
		local cancel = button(body, "CancelRebuild", "Cancel", false, nextOrder(), function()
			confirming = false
			render(Store.view())
		end)
		-- Cancel looks like a plain button but is the one a gamepad lands on.
		cancel.TextColor3 = INK
		cancel.AutoButtonColor = true
		firstButton = cancel
	end

	function render(state: Types.PlayerStateData)
		for _, child in body:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		firstButton = nil
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		local rebuildRow = Content.prestige("Rebuild")
		if confirming and state.wrenchTier < rebuildRow.requiredTier then
			confirming = false
		end
		if confirming then
			renderConfirm(state, nextOrder)
			if panel.Visible and UserInputService.GamepadEnabled and firstButton ~= nil then
				GuiService.SelectedObject = firstButton
			end
			return
		end
		label(body, "Rebuilds", string.format("Rebuilds: %d", state.prestigeCount), 16, DIM, nextOrder())
		local seasonTiers = Content.files().seasonTrack
		local nextTier = seasonTiers[state.seasonTier + 1]
		label(
			body,
			"SeasonTrack",
			if nextTier ~= nil
				then string.format(
					"Season 1: tier %d of %d, %d/%d XP",
					state.seasonTier,
					#seasonTiers,
					state.seasonXp,
					nextTier.xp
				)
				else string.format("Season 1: every tier reached (%d XP)", state.seasonXp),
			16,
			DIM,
			nextOrder()
		)
		label(body, "UpgradesTitle", "Upgrades", 18, GOLD, nextOrder())
		local tracks: { "Wrench" | "DroneShield" } = { "Wrench", "DroneShield" }
		for index = 1, #tracks do
			local track: "Wrench" | "DroneShield" = tracks[index]
			local tier = if track == "Wrench" then state.wrenchTier else state.shieldTier
			local text, cost = ProgressGui.upgradeText(track, tier)
			local made = button(body, track, text, cost ~= nil and state.coins >= cost, nextOrder(), function()
				upgrade:FireServer(track)
			end)
			firstButton = firstButton or made
		end
		-- A worn wrench (m16): its upgrade damage is off until repaired.
		if state.wrenchTier > 0 and state.wrenchWear >= Config.WRENCH_REPAIR_EVERY then
			button(
				body,
				"Repair",
				string.format("Repair the wrench: %d coins", Config.WRENCH_REPAIR_COST),
				state.coins >= Config.WRENCH_REPAIR_COST,
				nextOrder(),
				function()
					shopBuy:FireServer("Repair")
				end
			)
		end
		local canRebuild = state.wrenchTier >= rebuildRow.requiredTier
		button(
			body,
			"Rebuild",
			if canRebuild
				then string.format("%s: keep +%d%% pickups for good", rebuildRow.label, rebuildRow.coinBonusPercent)
				else string.format("%s (wrench tier %d)", rebuildRow.label, rebuildRow.requiredTier),
			canRebuild,
			nextOrder(),
			function()
				if canRebuild then
					confirming = true
					render(Store.view())
				end
			end
		)
	end

	-- Everything the panel shows: one redraw per message, not per key.
	render(Store.view())
	Store.subscribeMany({
		"coins",
		"boughtCoins",
		"prestigeCount",
		"seasonTier",
		"seasonXp",
		"wrenchTier",
		"shieldTier",
		"wrenchWear",
	}, function()
		render(Store.view())
	end)

	UiScale.attach(screen)
	screen.Parent = playerGui

	Controls.bind(
		"OpenProgress",
		Controls.onPress(function()
			panel.Visible = not panel.Visible
			if not panel.Visible and confirming then
				confirming = false
				render(Store.view())
			end
			if panel.Visible and UserInputService.GamepadEnabled and firstButton ~= nil then
				GuiService.SelectedObject = firstButton
			elseif not panel.Visible and GuiService.SelectedObject ~= nil then
				if GuiService.SelectedObject:IsDescendantOf(panel) then
					GuiService.SelectedObject = nil
				end
			end
		end)
	)
end

return ProgressGui
