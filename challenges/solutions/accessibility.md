# Accessibility, level 3: a HighContrast option

Starts from `m07-feel`.

The check is `challenges/accessibility.luau`. It calls the live `SettingsService`, so run it in Studio Play from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("accessibility")`. The Course Runner requires the test inside the server script's require cache, so it sees the live services.

An option is three things: a name the server accepts, an attribute every player starts with, and a client that reacts to it.

1. In `src/shared/Types.luau`, add the name to the union:

```lua
export type SettingName = "ReducedMotion" | "LargeText" | "HighContrast"
```

2. In `src/server/SettingsService.luau`, add it to `SETTINGS` and to `parseName`:

```lua
local SETTINGS: { SettingName } = { "ReducedMotion", "LargeText", "HighContrast" }

local function parseName(value: unknown): SettingName?
	if value == "ReducedMotion" then
		return "ReducedMotion"
	elseif value == "LargeText" then
		return "LargeText"
	elseif value == "HighContrast" then
		return "HighContrast"
	end
	return nil
end
```

`onPlayerAdded` already sets every name in `SETTINGS` to false, so the attribute exists before the client asks.

3. Give it a toggle in `src/client/SettingsGui.luau`:

```lua
toggle("HighContrast", "High contrast", 4)
```

4. Make it do something. In `Hud.luau`, after the panel is built:

```lua
Accessibility.onChanged(function()
	local high = player:GetAttribute("HighContrast") == true
	panel.BackgroundTransparency = if high then 0 else 0.18
	panelStroke.Thickness = if high then 3 else 1.5
end)
```

The test checks the server half: the default, the write, and that a number is refused. A value that is not a boolean must never reach `SetAttribute`, or a client could put any type it likes on its own Player.
