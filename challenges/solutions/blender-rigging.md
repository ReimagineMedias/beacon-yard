# Blender rigging, level 3

Starts from `m06-drone-wrench`.

Show this only after you have tried the rig yourself.

## Goal

A rigged drone in the place, with the bone tree a client script can rely on:

```
DroneRig (Model)
  Drone (MeshPart, with a MeshId)
    Root (Bone)            -- may be missing if Keep Zero Influence Bones was off
      Body (Bone)
        RotorFL (Bone)
        RotorFR (Bone)
        RotorBL (Bone)
        RotorBR (Bone)
```

## Blender

1. One mesh object named `Drone`, transforms applied, 1 Blender unit per stud.
2. An armature: `Root` at 0, 0, 0; `Body` parented to `Root`; the four rotor bones parented to `Body`, heads at the rotor centres. In Blender coordinates those are (±1.0735, ±0.791, 0.696), converted from the template's Roblox positions with Blender (x, -z, y).
3. Parent the mesh to the armature With Automatic Weights, then assign each rotor's vertices at weight 1 to its rotor group only, and the body to `Body`. `Root` stays empty.
4. Export FBX with the mesh and the armature selected: Forward Z Forward, Up Y Up (Roblox's Blender guide), Apply Scalings FBX Unit Scale, Add Leaf Bones off, Bake Animation off. The Blender positions in step 2 came from the template's older Forward -Z export, so with Z Forward the drone may face the other way in the Importer preview. The test reads bone names and hierarchy only, so it does not care.

## Studio

1. File, Import. Rig Type Custom. Keep Zero Influence Bones on, so `Root` survives. Upload to Roblox on.
2. Rename the imported Model to `DroneRig` and delete any extra copy in Workspace.
3. Right-click `DroneRig`, Save to File, and save it as `assets/roblox/DroneRig.rbxmx`. That folder is git-ignored and mapped to `ReplicatedStorage.Assets`.
4. Rebuild with `rojo build -o beacon-yard.rbxlx` and reopen the place.

## Check

Press Play, switch the command bar to the server and run:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["blender-rigging"])
challenge.run(nil)
```

Output should include `TEST PASS rig_model`, `TEST PASS rig_bones` and `TEST PASS rig_hierarchy`.

Do not commit `DroneRig.rbxmx`: it holds your mesh id. If Rojo rejects the file, save it as `.rbxmx`, not binary `.rbxm`.
