# Building by hand, Level 3

Starts from `m06-drone-wrench`. Open the place you built with `rojo build`, not a fresh baseplate.

Everything here is built by hand and saved in the place file. Rojo does not write terrain or hand-built parts back to `src/`, so save the place (File, Save to File) when you are done, and do not expect Git to keep it.

## The hill

1. Open the Terrain Editor (Home tab, Terrain). Pick **Draw** with the Grass material.
2. Outside the west wall (X below -52), paint a mound about 20 studs across. Use **Sculpt** to raise it and **Smooth** to round it.
3. Keep the brush away from the walls. Terrain inside the yard (between -44 and 44 on X and Z, above the floor) fails `building_yard_clear`.

## The arch

1. Insert a Block, Size `12, 10, 2`. Insert a Cylinder, rotate it 90 degrees so its round face looks along Z, Size `2, 8, 8`, and move it so it overlaps the lower middle of the block.
2. Select the cylinder and press **Negate** (Model tab, `Shift+Ctrl+N`, or `Shift+Cmd+N` on a Mac). It turns translucent red.
3. Select both and press **Union** (`Shift+Ctrl+G`).
4. Rename the result `YardArch`, parent it to Workspace (not under Yard, which MapBuilder rebuilds on every Play), and set Anchored to true.

## Check

From the command bar:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["building-in-studio"])
challenge.run(nil)
```

Passing lines: `TEST PASS building_hill`, `building_yard_clear`, `building_arch`, `building_arch_anchored`. A stock place prints `TEST FAIL building_hill` (no grass) and `TEST FAIL building_arch`.

The test reads voxels at a resolution of 4 studs and counts cells at least half full, so a thin smear of grass paint does not count. Twenty voxels is a small hill: roughly 1,280 cubic studs.
