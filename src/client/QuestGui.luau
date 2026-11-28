--!strict

-- The quest board (m16), the retention lesson's client half. K on a
-- keyboard, D-pad left on a gamepad, or the Quests button on a phone opens
-- and closes it. It shows the three dailies and the weekly with a progress
-- bar each, a Claim button on a finished row, and the streak with its
-- Grace Ready status. Everything comes from the Store (PlayerState); the
-- only request is ClaimQuest with the quest id, and the server decides
-- whether it pays. The panel redraws when the quests or the streak change.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local Controls = require(script.Parent.Controls)
local Store = require(script.Parent.Store)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local UiScale = require(Shared:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}

local GOLD = Color3.fromRGB(232, 184, 74)
local INK = Color3.fromRGB(245, 247, 250)
local DIM = Color3.fromRGB(160, 166, 176)
local READY = Color3.fromRGB(28, 122, 78)
local IDLE = Color3.fromRGB(48, 52, 60)

local QuestGui = {}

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

-- The text of one quest row.
function QuestGui.questText(quest: Types.QuestView): string
	local tag = if quest.kind == "weekly" then "Weekly: " else ""
	if quest.claimed then
		return string.format("%s%s  done", tag, quest.label)
	end
	return string.format(
		"%s%s  %d/%d  +%d",
		tag,
		quest.label,
		math.min(quest.progress, quest.target),
		quest.target,
		quest.reward
	)
end

-- The streak line: the count, and whether a missed day would be forgiven.
function QuestGui.streakText(count: number, graceReady: boolean): string
	return string.format(
		"Streak: %d day%s   %s",
		count,
		if count == 1 then "" else "s",
		if graceReady then "Grace Ready" else "Grace recharging"
	)
end

-- One quest row: the text, a progress bar, and a Claim button when it is
-- finished and unclaimed. Returns the Claim button, if any.
local function row(parent: Instance, quest: Types.QuestView, order: number, onClaim: () -> ()): TextButton?
	local ready = not quest.claimed and quest.progress >= quest.target
	local holder = Instance.new("Frame")
	holder.Name = "Quest_" .. quest.id
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = order
	holder.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = holder

	label(holder, "Text", QuestGui.questText(quest), 15, if quest.claimed then DIM else INK, 1)

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.new(1, 0, 0, 8)
	bar.BackgroundColor3 = IDLE
	bar.BorderSizePixel = 0
	bar.LayoutOrder = 2
	bar.Parent = holder
	corner(bar, 4)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(math.clamp(quest.progress / math.max(quest.target, 1), 0, 1), 1)
	fill.BackgroundColor3 = if ready or quest.claimed then READY else GOLD
	fill.BorderSizePixel = 0
	fill.Parent = bar
	corner(fill, 4)

	if not ready then
		return nil
	end
	local claim = Instance.new("TextButton")
	claim.Name = "Claim"
	claim.Size = UDim2.fromScale(1, 0)
	claim.AutomaticSize = Enum.AutomaticSize.Y
	claim.BorderSizePixel = 0
	claim.Selectable = true
	claim.FontFace = boldFont()
	claim.TextColor3 = INK
	claim.BackgroundColor3 = READY
	claim.Text = string.format("Claim +%d", quest.reward)
	claim.LayoutOrder = 3
	claim.Parent = holder
	corner(claim, 8)
	local inner = Instance.new("UIPadding")
	inner.PaddingTop = UDim.new(0, 8)
	inner.PaddingBottom = UDim.new(0, 8)
	inner.Parent = claim
	Accessibility.text(claim, 16)
	claim.Activated:Connect(onClaim)
	return claim
end

function QuestGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("QuestGui must run on the client")
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconQuests"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 25
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -16, 0.5, 0)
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

	label(panel, "Title", "Quest board", 22, INK, 1)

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
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.Parent = body

	local claimRemote = remote("ClaimQuest")
	local firstButton: TextButton? = nil

	local function render(state: Types.PlayerStateData)
		for _, child in body:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		firstButton = nil
		label(body, "Streak", QuestGui.streakText(state.streak, state.streakGraceReady), 16, GOLD, 1)
		for index, quest in state.quests do
			local made = row(body, quest, index + 1, function()
				claimRemote:FireServer(quest.id)
			end)
			firstButton = firstButton or made
		end
	end

	render(Store.view())
	Store.subscribeMany({ "quests", "streak", "streakGraceReady" }, function()
		render(Store.view())
	end)

	UiScale.attach(screen)
	screen.Parent = playerGui

	Controls.bind(
		"OpenQuests",
		Controls.onPress(function()
			panel.Visible = not panel.Visible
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

return QuestGui
