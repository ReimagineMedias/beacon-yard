# Input level 3: a second action that does not steal the wrench

Starts from `m06-drone-wrench`.

The check is `challenges/input-mobile.luau`. It is not part of the default suite. Run it on the client, the same way as `tests/client.luau`:

```lua
require(game.ReplicatedStorage.GameTests.challenges["input-mobile"]).run(nil)
```

`ContextActionService` must have an action named `YardHint` with `createTouchButton` true, `Enum.KeyCode.G`, and `Enum.KeyCode.ButtonL2`. `WrenchSwing` must still be bound. `SetTitle("YardHint", "Hint")` is the label the chapter asks for. The binding table is what the test reads.

## Sketch

In `CombatClient`, next to the wrench binding:

```lua
ContextActionService:BindAction(
	"YardHint",
	function(_name: string, state: Enum.UserInputState, _input: InputObject)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		return Enum.ContextActionResult.Sink
	end,
	true,
	Enum.KeyCode.G,
	Enum.KeyCode.ButtonL2
)
ContextActionService:SetTitle("YardHint", "Hint")
```

Do not bind `Q` or `F` on this action. `Q` is `CameraFieldOfView`. `F` and `ButtonR2` stay on `WrenchSwing`. The callback may later open the settings screen from the UI chapter. Sinking `Begin` is enough for this check.
