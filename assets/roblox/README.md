# Your mesh models

`node scripts/gen-assets.mjs` writes the Coin, Beacon, Drone and Wrench models here from `assets/templates/` and the mesh ids in your `src/shared/Ids.local.luau`. Git ignores the `.rbxmx` files in this folder. Rojo maps the folder to `ReplicatedStorage.Assets`.

A model is written only when all of its mesh ids are set. With none here, the game uses plain stand-in parts and prints one `[Ids]` warning per model.
