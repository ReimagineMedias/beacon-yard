# Texture credits

Every texture in this folder comes from [ambientCG](https://ambientcg.com) and is under the **Creative Commons CC0 1.0 Universal** licence: public domain, no attribution required. The licence page is <https://docs.ambientcg.com/license/> and the legal text is <https://creativecommons.org/publicdomain/zero/1.0/legalcode>. We credit ambientCG anyway, because it tells you where the maps came from.

These files are an exception to `LICENSE-ART.md`: they stay CC0, not CC BY 4.0.

All four sets were downloaded on 2026-11-13 as the 1K JPG download (1024 by 1024 pixels). Only the maps Roblox uses were kept: Color, NormalGL, Roughness and, where the set has one, Metalness. Roblox reads tangent-space normal maps in the OpenGL format, so the `NormalGL` file is the right one; the `NormalDX` file in the same download is not.

| Folder | ambientCG asset | Source | Used for | Maps |
|---|---|---|---|---|
| `metal_plate/` | Metal Plates 014 | <https://ambientcg.com/view?id=MetalPlates014> | Walkway variant, drone rotors, wrench, beacon | Color, NormalGL, Roughness, Metalness |
| `concrete/` | Concrete 030 | <https://ambientcg.com/view?id=Concrete030> | Shop and floor variants | Color, NormalGL, Roughness |
| `painted_metal/` | Painted Metal 016 | <https://ambientcg.com/view?id=PaintedMetal016> | Drone body | Color, NormalGL, Roughness, Metalness |
| `rust/` | Metal 041 B | <https://ambientcg.com/view?id=Metal041B> | Wall variant | Color, NormalGL, Roughness, Metalness |

Download links, for a fresh copy: `https://ambientcg.com/get?file=<asset id>_1K-JPG.zip`, for example `https://ambientcg.com/get?file=MetalPlates014_1K-JPG.zip`.

## Using them

1. Import each map as an image with Studio's Asset Manager (Window > Asset Manager > Bulk Import). Right-click an imported image and copy its asset id.
2. Put the ids in `src/shared/Ids.local.luau` under the matching keys: `METAL_PLATE_COLOR_MAP_ID`, `METAL_PLATE_NORMAL_MAP_ID`, and so on. The keys are listed in `src/shared/Ids.luau`.
3. Run `node scripts/gen-assets.mjs`, then rebuild the place file.

Up to `m12`, the walkway slot (`STEEL_PLATE_COLOR_MAP_ID`) was meant for a steel plate generated with ComfyUI and SDXL-Turbo, and the other texture slots for images from Studio's material generator. A model's licence decides whether you may ship what it generates, and that is hard to check. From `m13` the texture slots are these four CC0 sets, so every image has a licence you can read.
