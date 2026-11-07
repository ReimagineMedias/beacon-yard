# Physics level 3: a second rope

Starts from `m06-drone-wrench`.

The check is `challenges/physics.luau`. It is not part of the default suite. It looks under `Workspace.Yard.PhysicsExhibit` for a `RopeConstraint` named `GuideRope`.

`Length` is 4. `Visible` is true. `Attachment0` and `Attachment1` are parented to anchored parts. The crate rope stays `CrateRope` at length 8.

No bindable is required. The exhibit already exists on the server after `ExhibitService.start`. Invoke from the server command:

```lua
require(game.ReplicatedStorage.GameTests.challenges.physics).run(nil)
```

## Sketch

Inside `ExhibitService.start`, after the crate rope, add two anchored pegs and a rope. `part` and `pointAttachment` are already in the file.

```lua
local pegA = part(exhibit, "GuidePegA", Vector3.new(0.4, 2, 0.4), Vector3.new(-26, 1, -26), Color3.fromRGB(70, 74, 82), Enum.Material.Metal, true)
local pegB = part(exhibit, "GuidePegB", Vector3.new(0.4, 2, 0.4), Vector3.new(-26, 1, -22), Color3.fromRGB(70, 74, 82), Enum.Material.Metal, true)
local guide = Instance.new("RopeConstraint")
guide.Name = "GuideRope"
guide.Attachment0 = pointAttachment(pegA, "GuideA", Vector3.new(0, 1, 0))
guide.Attachment1 = pointAttachment(pegB, "GuideB", Vector3.new(0, 1, 0))
guide.Length = 4
guide.Visible = true
guide.Parent = pegA
```

The pegs are 4 studs apart. The rope goes taut. It does not replace `CrateRope`.
