# Mesh model templates

Each file is a Roblox model with `{{KEY}}` where an asset id goes. The keys are the mesh and texture ids in `src/shared/Ids.luau`. `node scripts/gen-assets.mjs` fills them from your `Ids.local.luau` and writes the result to `assets/roblox/`. Sizes and offsets are in studs (1 Blender unit is 1 stud). The meshes behind these templates came from an early FBX export (scale 1, apply unit scale off, Forward -Z, Up Y) that the Importer read as centimetres, so they arrived 100 times too big; each `size` here scales the mesh back to studs. Roblox's current Blender guide recommends Apply Scalings: FBX Unit Scale with Z Forward and Y Up for new exports. The templates were not changed to match.

`materials/` holds one MaterialVariant per file, filled the same way from the texture ids and written to `assets/materials/`. Their maps are the CC0 textures in `assets/textures/`.

The Drone joins its four rotors to the body with Motor6D joints named `Rotor<XX>Motor` (from `m13`), so the client can spin them through `Motor6D.Transform`. A skinned drone exported from Blender with Bones named `Rotor<XX>` spins the same way.

These files hold no ids, so they are safe to commit. Rojo does not read this folder.
