# Canopy reference

Starts from `m06-drone-wrench`.

Add this near the end of `MapBuilder.build`, after the yard folder exists and before the `return`. `anchoredPart` already sets `Anchored`. `CanCollide` defaults to true, so turn it off.

```lua
local canopy = anchoredPart(
	"Canopy",
	Vector3.new(20, 1, 20),
	CFrame.new(0, 14, 0),
	STONE,
	Enum.Material.SmoothPlastic,
	yard
)
canopy.CanCollide = false
```

Parent is `yard`, so the instance path is `Workspace.Yard.Canopy`. The center Y is 14, which is above `CrystalAnchor` at y 6. X and Z are 0.

Run `challenges/world-building.luau` from the server script's require cache during Play. The command bar is a different cache. `challenges/README.md` describes the runner. The module returns `{ name, run }`. Call `run({})`.

Passing lines:

- `TEST PASS canopy_present`
- `TEST PASS canopy_size`
- `TEST PASS canopy_place`
- `TEST PASS canopy_flags`
