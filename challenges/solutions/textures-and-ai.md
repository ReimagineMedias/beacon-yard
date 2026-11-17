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


## Paper trail (added for the m13 lesson)

Starts from `m13-art-pass`. The same checklist, plus the record a reviewer needs.

7. A texture log row exists for the image: the tool or model, the prompt or the page it came from, its licence and the card or terms URL, and the date. For a CC0 download, the row goes in `assets/textures/CREDITS.md`; for anything else, in your own notes, never in a committed file that holds an id.
8. You wrote down whether you rejected or accepted the image after looking at it on a real part, and why.
9. With the id left at 0, `node scripts/gen-assets.mjs` lists the variant as skipped, the server prints one `[Ids]` warning that names it, and the part keeps its plain base material.
10. `node scripts/check-ids.mjs` passes.

If the model is SDXL-Turbo, remember its licence card lists `sai-nc-community`. This repo's art is CC BY 4.0, so do not commit its output. A model whose card lists a permissive licence, such as Apache-2.0, is the safer choice to commit, after you read that card yourself.
