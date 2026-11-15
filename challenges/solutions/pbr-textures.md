# PBR textures: your own CC0 material, start to finish

Starts from `m13-art-pass`. A checklist with no Luau test.

The goal is a fifth MaterialVariant from a CC0 texture, on the yard's crates or the shop, with the source written down.

1. Pick a set on [ambientCG](https://ambientcg.com) whose licence is CC0 (every ambientCG asset is). Download the 1K JPG zip, for example `https://ambientcg.com/get?file=CorrugatedSteel005_1K-JPG.zip`.
2. Keep only the maps Roblox reads: `Color`, `NormalGL` (not `NormalDX`; Roblox expects OpenGL normal maps), `Roughness`, and `Metalness` if the set has one. Put them in `assets/textures/<folder>/`.
3. Add a row to `assets/textures/CREDITS.md`: folder, asset name, the `https://ambientcg.com/view?id=...` link, what it is used for, and which maps you kept.
4. Add the keys to `src/shared/Ids.luau` at 0, and to `Ids.local.example.luau`: `CORRUGATED_COLOR_MAP_ID`, `CORRUGATED_NORMAL_MAP_ID`, `CORRUGATED_ROUGHNESS_MAP_ID`, `CORRUGATED_METALNESS_MAP_ID`.
5. Copy `assets/templates/materials/beacon_yard_plate.rbxmx` to `beacon_yard_corrugated.rbxmx`. Change the `Name`, the `{{KEY}}` placeholders, and `BaseMaterial` to the token of the material your parts use (`CorrugatedPlate` is 1040). Set `StudsPerTile` to the size one tile should cover.
6. Import the images with Studio's Asset Manager, copy each asset id into your `Ids.local.luau`, and run `node scripts/gen-assets.mjs`. It prints `material beacon_yard_corrugated -> assets/materials/...`.
7. Add a slot to `WorldLook.SLOTS` with the same base material and the variant name, and call `WorldLook.apply(part, "<slot>")` from `MapBuilder` for the parts you want.
8. Rebuild the place file and open it. Live sync does not create MaterialVariants with a BaseMaterial, because a running script cannot set that property.

Check: `node scripts/check-ids.mjs` still passes, because the new ids live only in your git-ignored `Ids.local.luau`. With the ids at 0, the parts keep their plain material and the server prints one `[Ids]` warning listing the missing variant.
