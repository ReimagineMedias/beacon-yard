# AI-assisted development, level 3

Starts from `m05-the-round`.

Show this only after you have written your own prompt and checked the diff.

## Prompt you can paste

Create a ModuleScript on disk at `src/shared/AiCheck.luau`. It returns a table. `idleObjective()` returns exactly this string and no period:

`Go to the beacon and hold E to start the drill`

That is the Idle HUD label in `src/client/Hud.luau`. The first-join toast (from `m06`) adds a period. Do not copy the toast. Do not edit `CoinService`, `DataService`, `leaderstats`, or `Config`. Do not insert a LocalScript.

## Module that satisfies the test

```lua
--!strict

local AiCheck = {}

function AiCheck.idleObjective(): string
	return "Go to the beacon and hold E to start the drill"
end

return AiCheck
```

## Checklist

1. The diff is only `src/shared/AiCheck.luau`. A Studio-only script will vanish on the next `rojo serve`.
2. The string matches `IDLE_OBJECTIVE` in `Hud.luau`, with no period.
3. No new script writes `Coins.Value`.
4. After serve, Explorer shows `ReplicatedStorage.Shared.AiCheck`.
5. `selene src/shared/AiCheck.luau` is quiet.
6. Start Play and run this on the server:

```lua
local tests = game:GetService("ReplicatedStorage"):WaitForChild("GameTests")
local challenge = require(tests.challenges:WaitForChild("ai-assisted-dev"))
challenge.run(nil)
```

You want `TEST PASS ai_check_present` and `TEST PASS ai_check_idle_line`.
