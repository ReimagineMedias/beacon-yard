# Playtesting, Level 3

Starts from `m03-coins-count`.

The server boot script is the thing that runs when you press Play. Mark that session from the server.

In `src/server/init.server.luau`, add `RunService` next to the other service locals:

```lua
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
```

Before the first service starts, add:

```lua
if RunService:IsServer() then
	workspace:SetAttribute("PlaytestMode", "Server")
end
```

A new file dropped into `src/server` becomes a ModuleScript. Rojo does not run it. This boot script is the Script, so the attribute is set as soon as Play starts the server. The same lines in a LocalScript would run with `IsServer()` false, and the server would never see the attribute.

`PlaytestMode` is not one of the suite's test attributes. Stop drops it with the rest of the runtime copy.

Sync, press Play, and wait until `Workspace.Yard` exists. From the server command bar:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.playtesting)
challenge.run(nil)
```

Output should contain `TEST PASS playtesting_mode`.

Run mode starts the server and inserts nobody. The module then prints `TEST FAIL playtesting_player`. Use Play.
