# Mobile budgets challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried. Edit only `challenges/mobile_budgets_work.luau`.

```lua
function Work.textureCost(width: number, height: number): number
	return (width * height) / (512 * 512)
end

function Work.radiiValid(minRadius: number, targetRadius: number): boolean
	return targetRadius > minRadius
end

function Work.streamingCanHide(container: string, streamingEnabled: boolean): boolean
	return streamingEnabled and container == "Workspace"
end
```

Graphics memory follows the pixel count, so a 1024 by 1024 texture costs four times a 512 by 512 one, and a 1024 by 256 strip costs the same as 512 by 512. The streaming page says the target radius should be larger than the minimum radius. Only descendants of Workspace stream.

`streamingCanHide` answers one narrow question. A client script still uses `WaitForChild` for things the server creates at runtime, such as `Workspace.Yard`, which `MapBuilder` builds after the client may already be running. That is replication timing, not streaming.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["mobile-budgets"])
challenge.run(nil)
```

Passes: `texture_base`, `texture_1024`, `texture_256`, `texture_strip`, `radii_default`, `radii_equal`, `radii_inverted`, `stream_workspace`, `stream_replicated`, `stream_off`.
