# Localization challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/localization_work.luau`.

The localization table gets one entry with a parameter instead of one entry per number:

| Key | Source | fr | es |
|---|---|---|---|
| `Hud_NextDrill` | `Next drill in {Seconds:int}s` | `Prochain exercice dans {Seconds:int} s` | `Siguiente simulacro en {Seconds:int} s` |

```lua
function Work.nextDrillText(translator: TranslatorLike?, seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	local english = string.format("Next drill in %ds", whole)
	if translator == nil then
		return english
	end
	local ok, text = pcall(function()
		return translator:FormatByKey(Work.KEY, { Seconds = whole })
	end)
	if ok and typeof(text) == "string" then
		return text
	end
	return english
end
```

`FormatByKey` throws when the key is missing, so the call sits in `pcall` and the HUD keeps the English line. In the game, the translator comes from `LocalizationService:GetTranslatorForPlayerAsync(Players.LocalPlayer)`, also inside `pcall`, because it can fail too.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.localization)
challenge.run(nil)
```

Passes: `uses_translator`, `uses_key`, `rounds_up`, `returns_translation`, `fallback_english`, `fallback_on_error`, `never_negative`.
