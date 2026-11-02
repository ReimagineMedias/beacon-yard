# Rojo and Git, level 3

Starts from `m03-coins-count`.

Show this only after you have tried the sync yourself.

## Goal

Add a module on disk and see it appear under `ServerScriptService.Server` without building a new rbxlx.

## File

`src/server/SyncProbe.luau`

```lua
--!strict

local SyncProbe = {}

function SyncProbe.stamp(): string
	return "rojo-sync"
end

return SyncProbe
```

## Check

1. `rojo serve` is running and the plugin is connected.
2. Save the file. Explorer shows `ServerScriptService.Server.SyncProbe`. You did not need `rojo build`.
3. Start Play. In the server datamodel, run:

```lua
local tests = game:GetService("ReplicatedStorage"):WaitForChild("GameTests")
local challenge = require(tests.challenges:WaitForChild("rojo-and-git"))
challenge.run(nil)
```

Output should include `TEST PASS sync_probe_synced` and `TEST PASS sync_probe_stamp`.

4. Delete the file when you are done, unless you meant to keep the probe. Do not commit a built place file.
