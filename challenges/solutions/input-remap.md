# Input, level 2: remap a control

Starts from `m07-feel`.

The check is `challenges/input-remap.luau`. Run it on the client, the same way as `tests/client.luau`:

```lua
require(game.ReplicatedStorage.GameTests.challenges["input-remap"]).run(nil)
```

Every binding lives in `src/client/Controls.luau`. `CombatClient` asks `Controls.bind("WrenchSwing", ...)` for its action and never names a key itself, so the remap is one line. Add `Enum.KeyCode.ButtonR1` to the `WrenchSwing` inputs:

```lua
WrenchSwing = {
	title = "Swing",
	inputs = { Enum.KeyCode.F, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonR1 },
	touchButton = true,
},
```

Save, and Rojo syncs the module. Stop and start Play, because `BindAction` runs once when the client starts.

Why this is the whole change: `ContextActionService:BindAction` takes any number of inputs after the touch flag, and `Controls.bind` passes the list with `table.unpack`. The test reads `GetAllBoundActionInfo()`, which is the same table Roblox uses to route the press.

Do not put `ButtonR1` on `CameraFieldOfView` as well. Two actions bound to one input means only the most recently bound one gets the press.
