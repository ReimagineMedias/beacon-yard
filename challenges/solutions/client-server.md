# Client and server, level 3

Starts from `m06-drone-wrench`.

A part the server parents under the yard replicates. A part a LocalScript creates does not. `ServerLesson` is the server part.

In `MapBuilder.build`, after `Workspace.Yard` exists and is parented, before the function returns:

```lua
local lesson = Instance.new("Part")
lesson.Name = "ServerLesson"
lesson.Anchored = true
lesson.Size = Vector3.new(2, 1, 2)
lesson.CFrame = CFrame.new(0, 3, 0)
lesson.Parent = yard
```

Do not create this part from `src/client`.

During Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["client-server"]).run()
```

Output should contain `TEST PASS client_server_marker`.
