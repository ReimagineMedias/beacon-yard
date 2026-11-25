# PBR textures, level 3: test the fifth variant

Starts from `m13-art-pass`.

Show this only after you have tried the variant yourself. The written steps for making it are in [pbr-textures.md](pbr-textures.md). This page is the check.

## Goal

A MaterialVariant named `beacon_yard_corrugated`, built on `CorrodedMetal`, with a tile size, worn by at least one part under `Workspace.Yard`.

## Wire it into the yard

After `gen-assets` has written the variant and you rebuilt the place, add a slot to `WorldLook.SLOTS` in `src/server/WorldLook.luau`, with the same base material and the variant name:

```lua
corrugated = {
	material = Enum.Material.CorrodedMetal,
	variant = "beacon_yard_corrugated",
},
```

Add `"corrugated"` to the `Slot` type, then call `WorldLook.apply(part, "corrugated")` from `MapBuilder` for the parts you want, for example a scrap stack such as `ScrapStack2`. Avoid parts whose own material matters, such as the Concrete shop counter: `WorldLook.apply` sets the part's material to the slot's base material (CorrodedMetal).

## Check

Press Play, switch the command bar to the server and run the Course Runner:

```lua
game.ServerScriptService.RunGameTests:Invoke("textures-pbr", "textures-pbr-variant")
```

The runner requires the test inside the server script's require cache, so it sees the built yard. It prints `PASS CODE: BY-XXXX-XXXX` when every check passes.

Output should include `TEST PASS variant_present`, `TEST PASS variant_base` and `TEST PASS variant_applied`.

On the stock game the first line is `TEST FAIL variant_present`. The test does not read the map ids: those properties need plugin security. Check the maps yourself by selecting the variant in MaterialService and looking at its Properties.
