# Mesh model templates

Each file is a Roblox model with `{{KEY}}` where an asset id goes. The keys are the mesh and texture ids in `src/shared/Ids.luau`. `node scripts/gen-assets.mjs` fills them from your `Ids.local.luau` and writes the result to `assets/roblox/`. Sizes and offsets are in studs (1 Blender unit is 1 stud).

These files hold no ids, so they are safe to commit. Rojo does not read this folder.
