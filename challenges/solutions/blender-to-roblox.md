# Blender to Roblox, level 3

Starts from `m06-drone-wrench`.

There is no Luau test. The acceptance is this checklist and an Explorer screenshot.

## Import the cone

Export `TrafficCone` to FBX with the generator's choices: selected mesh only, scale 1, apply unit scale off, forward -Z, up Y, triangulate.

In Studio, File, then Import.

1. Scale Unit: Studs.
2. Upload to Roblox: on, once you trust the scale. Use off for a throwaway size check.
3. Creator: you.
4. Add to Workspace: on, so this private place is granted access.
5. Leave Import as Package off, Rig Type at No Rig, Make Double Sided off.
6. After import, set CollisionFidelity to Box. The cone is a costume, not a floor.
7. Asset privacy: Restricted. Grant your own Beacon Yard experience (the `PLACE_ID` in your `Ids.local.luau`). Do not switch the experience to public.

Screenshot Explorer with the MeshPart selected. The name `TrafficCone`, MeshId, and CollisionFidelity should be readable. The gameplay coin in `CoinService` stays the invisible 1.6 stud part. Do not replace it.

Your screenshot is your proof. If you want the cone in the game, put its mesh id in your git-ignored `Ids.local.luau`, never in a committed file.

## Test-graded check

`challenges/blender-to-roblox.luau` checks the same import end to end. It fails on the stock game, which ships no uploaded coin.

1. Put your coin's mesh id in the git-ignored `src/shared/Ids.local.luau` as `COIN_MESH_ID`.
2. Run `node scripts/gen-assets.mjs`. It prints `model Coin -> assets/roblox/Coin.rbxmx`.
3. Rebuild with `rojo build -o beacon-yard.rbxlx` and reopen the built place.
4. Press Play, wait for the coins, switch the command bar to the server and run:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["blender-to-roblox"])
challenge.run(nil)
```

Output should include `TEST PASS coin_template`, `TEST PASS coin_costume_flags` and `TEST PASS coin_visual_uploaded`. The template already sets Box collision with collision and touch off. If `coin_costume_flags` fails, someone edited `assets/templates/Coin.rbxmx`; restore it.
