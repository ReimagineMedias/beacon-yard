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

## Example (`src/client/SettingsGui.luau`)

From `m14-ship` on, `src/client/SettingsGui.luau` already exists: it builds the `BeaconSettings` ScreenGui (DisplayOrder 30, ResetOnSpawn false, a `UIListLayout` panel with the two accessibility toggles) and `init.client.luau` already calls `SettingsGui.start()`. Do not create a second file: two ScreenGuis named `BeaconSettings` would fight, and replacing the file would delete the accessibility options. Add the mute button to the panel instead, right after the `toggle("LargeText", "Larger text", 3)` line:

```lua
	local mute = Instance.new("TextButton")
	mute.Name = "MuteButton"
	mute.Size = UDim2.fromScale(1, 0)
	mute.AutomaticSize = Enum.AutomaticSize.Y
	mute.BorderSizePixel = 0
	mute.FontFace = boldFont()
	mute.TextColor3 = INK
	mute.TextWrapped = true
	mute.LayoutOrder = 4
	mute.Parent = panel
	corner(mute, 8)
	Accessibility.text(mute, 18)
	local function renderMute()
		local muted = player:GetAttribute("MusicMuted") == true
		mute.Text = if muted then "Music: Off" else "Music: On"
		mute.BackgroundColor3 = if muted then OFF else ON
	end
	mute.Activated:Connect(function()
		player:SetAttribute("MusicMuted", player:GetAttribute("MusicMuted") ~= true)
	end)
	player:GetAttributeChangedSignal("MusicMuted"):Connect(renderMute)
	renderMute()
```
