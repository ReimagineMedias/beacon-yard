--!strict

-- A small panel with the two accessibility options. P on a keyboard,
-- D-pad up on a gamepad, or the Settings button on a phone opens and
-- closes it. Each toggle asks the server to flip the player attribute;
-- the label changes only when the attribute comes back, so what you see
-- is what the server stored.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local Store = require(script.Parent.Store)
local Controls = require(script.Parent.Controls)

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local UiScale = require(sharedFolder:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}
local Types = require(sharedFolder:WaitForChild("Types"))

type SettingName = Types.SettingName

local GOLD = Color3.fromRGB(232, 184, 74)
local INK = Color3.fromRGB(245, 247, 250)
local ON = Color3.fromRGB(28, 122, 78)
local OFF = Color3.fromRGB(48, 52, 60)

local SettingsGui = {}

local function boldFont(): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
end

local function corner(parent: Instance, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

function SettingsGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("SettingsGui must run on the client")
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconSettings"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 30
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -16, 0, 16)
	panel.Size = UDim2.fromOffset(320, 0)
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
	layout.Padding = UDim.new(0, 10)
	layout.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 30)
	title.FontFace = boldFont()
	title.TextColor3 = INK
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "Settings"
	title.LayoutOrder = 1
	title.Parent = panel
	Accessibility.text(title, 22)

	local buttons: { TextButton } = {}

	local function toggle(name: SettingName, label: string, order: number)
		local button = Instance.new("TextButton")
		button.Name = name
		button.Size = UDim2.fromScale(1, 0)
		button.AutomaticSize = Enum.AutomaticSize.Y
		button.BorderSizePixel = 0
		button.AutoButtonColor = true
		button.Selectable = true
		button.FontFace = boldFont()
		button.TextColor3 = INK
		button.TextWrapped = true
		button.LayoutOrder = order
		button.Parent = panel
		corner(button, 8)
		Accessibility.text(button, 18)

		local inner = Instance.new("UIPadding")
		inner.PaddingTop = UDim.new(0, 10)
		inner.PaddingBottom = UDim.new(0, 10)
		inner.Parent = button

		-- The toggle shows the setting from the player's replicated state
		-- (Store, m15), the copy every screen reads.
		local function isOn(): boolean
			local on: boolean = Store.read("settings." .. name)
			return on
		end
		local function render()
			local on = isOn()
			button.Text = string.format("%s: %s", label, if on then "on" else "off")
			button.BackgroundColor3 = if on then ON else OFF
		end
		Store.watch("settings", function()
			render()
		end)
		-- Larger text also changes the button's own size.
		Accessibility.onChanged(render)
		button.Activated:Connect(function()
			Accessibility.request(name, not isOn())
		end)
		table.insert(buttons, button)
	end

	toggle("ReducedMotion", "Reduced motion", 2)
	toggle("LargeText", "Larger text", 3)

	UiScale.attach(screen)
	screen.Parent = playerGui

	Controls.bind(
		"OpenSettings",
		Controls.onPress(function()
			panel.Visible = not panel.Visible
			if panel.Visible and UserInputService.GamepadEnabled then
				GuiService.SelectedObject = buttons[1]
			elseif not panel.Visible and GuiService.SelectedObject ~= nil then
				if GuiService.SelectedObject:IsDescendantOf(panel) then
					GuiService.SelectedObject = nil
				end
			end
		end)
	)
end

return SettingsGui
