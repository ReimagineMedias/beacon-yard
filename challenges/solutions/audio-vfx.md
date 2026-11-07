# Audio and VFX level 3: busier motes during the drill

Starts from `m06-drone-wrench`.

The check is `challenges/audio-vfx.luau`. It is not part of the default suite. `LampMotes.Rate` stays 8 while `RoundPhase` is anything other than `Active`. During `Active` the rate is 30. When the phase returns to `Idle`, the rate is 8 again.

The test sets `TestRoundSeconds` and `TestCooldownSeconds` to 1, calls `RoundService.requestStart`, and reads `Workspace.Yard.PhysicsExhibit.Lamp.LampMotes`.

Run it from the server script cache with a temporary bindable named `RunAudioChallenge`, on the same pattern as `RunGameTests`. Delete the bindable after.

## Sketch

At the end of `ExhibitService.start`, `motes` is still in scope:

```lua
local function applyMotes()
	local phase = workspace:GetAttribute("RoundPhase")
	motes.Rate = if phase == "Active" then 30 else 8
end

applyMotes()
workspace:GetAttributeChangedSignal("RoundPhase"):Connect(applyMotes)
```

`RoundService` already writes `RoundPhase`. Do not change `Config`, the point light, or the sound map. Rate 8 is still the idle exhibit.
