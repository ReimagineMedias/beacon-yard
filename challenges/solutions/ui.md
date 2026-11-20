# UI level 3: a client-only settings panel

Starts from `m06-drone-wrench` (using `challenges/ui.luau` from the latest `main`).

The check is `challenges/ui.luau`. It is not part of the default suite, and it runs **on the client** during Play from the client command bar:

```lua
require(game.ReplicatedStorage.GameTests.challenges.ui).run(nil)
```

No `DataService` or `DataStoreService` is needed here; Module 6 adds server-side saving for player settings later.

## What the test checks

1. `ui_settings_gui`: `Players.LocalPlayer.PlayerGui.BeaconSettings` exists, is a `ScreenGui`, has `ResetOnSpawn = false`, and has `DisplayOrder > 20` (so it draws above the shop's `DisplayOrder = 20`).
2. `ui_settings_button`: Inside `BeaconSettings`, there is a `UIListLayout` (or `UIGridLayout`) and a `TextButton` named `MuteButton` with non-empty `Text`.
3. `ui_settings_toggle`: Setting `LocalPlayer:SetAttribute("MusicMuted", false)` and then `true` changes `MuteButton.Text`, proving the panel listens to `GetAttributeChangedSignal("MusicMuted")`.

## Example module (`src/client/SettingsGui.luau`)

Create `src/client/SettingsGui.luau` and call `SettingsGui.start()` from `src/client/init.client.luau`:

```lua
--!strict

local Players = game:GetService("Players")

local SettingsGui = {}

function SettingsGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconSettings"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 25
	screen.IgnoreGuiInset = false
	screen.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -16, 0, 72)
	panel.Size = UDim2.fromOffset(180, 64)
	panel.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	panel.Parent = screen

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	local button = Instance.new("TextButton")
	button.Name = "MuteButton"
	button.Size = UDim2.new(1, 0, 1, 0)
	button.TextSize = 18
	button.TextColor3 = Color3.new(1, 1, 1)
	button.BackgroundColor3 = Color3.fromRGB(36, 92, 168)
	button.Parent = panel

	local function refresh()
		local muted = player:GetAttribute("MusicMuted") == true
		button.Text = if muted then "Music: Off" else "Music: On"
	end

	button.Activated:Connect(function()
		local muted = player:GetAttribute("MusicMuted") == true
		player:SetAttribute("MusicMuted", not muted)
	end)

	player:GetAttributeChangedSignal("MusicMuted"):Connect(refresh)
	refresh()
end

return SettingsGui
```
