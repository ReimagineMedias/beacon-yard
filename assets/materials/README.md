# Your material variants

`node scripts/gen-assets.mjs` writes one MaterialVariant per texture set here from the texture ids in your `src/shared/Ids.local.luau`. Git ignores the `.rbxmx` files in this folder. Rojo maps the folder to `MaterialService`.

They live in the place file because a running server script cannot set `MaterialVariant.BaseMaterial`. With none here, walls, floor and walkway keep their plain Roblox materials and the server prints one `[Ids]` warning.
