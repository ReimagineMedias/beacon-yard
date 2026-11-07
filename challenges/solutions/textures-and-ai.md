# Textures and AI, level 3

Starts from `m06-drone-wrench`.

There is no Luau test. A generated image id belongs to your account. The test suite cannot see it unless you hard-code it, and this challenge does not ask for that.

## One reviewed texture

Use either path.

ComfyUI on your machine: a tileable image, saved as a PNG, edges checked by placing four copies in a square.

Or Studio: Material Generator for a repeating surface, or Texture Generator on the imported cone. Fast is a 1K diffuse map. Quality is a 4K PBR set parented as a SurfaceAppearance.

## Checklist

1. You looked at the image before upload. Seams, text, and a copied logo are reasons to reject it.
2. The checkpoint license allows you to ship the picture. ComfyUI the program is not the license of the model.
3. The asset is Restricted, and this private place can load it.
4. Screenshot Properties. For a mesh, SurfaceAppearance shows ColorMap filled in. For a wall, the MaterialVariant name and Studs Per Tile are readable.
5. Put the numeric asset id in your git-ignored `Ids.local.luau`, never in `Config.luau` or any committed file. `node scripts/check-ids.mjs` fails if one slips in.
6. `WorldLook` keeps the base material when a variant is missing. Rejecting your image (id 0) must leave the yard on the base material.

