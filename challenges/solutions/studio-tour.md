# Studio tour, Level 3

Starts from `m06-drone-wrench`.

A part you create from the command bar during Play lives on the runtime copy. Stop throws that copy away. The next Play does not rebuild it, because the part was never in a script.

`MapBuilder.build` runs on every Play. A part created there comes back after Stop, because the script is still on disk. The instance itself does not survive Stop. The call does.

In `src/server/MapBuilder.luau`, inside `MapBuilder.build`, after the bollard loop and before the `return`:

```lua
local tourMarker = anchoredPart(
	"TourMarker",
	Vector3.new(4, 1, 4),
	CFrame.new(36, 8, -36),
	STONE,
	Enum.Material.SmoothPlastic,
	yard
)
tourMarker.CanCollide = false
```

`anchoredPart` sets `Anchored` before `Parent`. `CanCollide` stays at the default true unless you turn it off. The part sits inside the yard, clear of the spawn, the pads, and the shop. Parent is `yard`, so the path is `Workspace.Yard.TourMarker`.

Sync, press Play, and wait for Yard. From the server command bar:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["studio-tour"])
challenge.run(nil)
```

Passing lines:

- `TEST PASS studio_tour_marker`
- `TEST PASS studio_tour_marker_flags`
- `TEST PASS studio_tour_marker_size`
- `TEST PASS studio_tour_marker_place`

Press Stop. TourMarker is gone, and so is Yard. Press Play again. MapBuilder builds both. Leave the call in the file. This is not TourBlock from the level 2 challenge. TourBlock was an edit-mode insert you delete. TourMarker stays in the script.
