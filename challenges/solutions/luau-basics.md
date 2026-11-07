# Luau basics, level 3

Starts from `m06-drone-wrench`.

`Config.PAD_COUNT` is the pad count. MapBuilder reads it. The loop still starts at 1, so the first part is Pad1.

In `src/shared/Config.luau`, inside the Config table, add:

```lua
PAD_COUNT = 6,
```

Put it next to `COIN_VALUE`.

In `src/server/MapBuilder.luau`, require Config the same way the file already requires MeshForge:

```lua
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	PAD_COUNT: number,
}
```

Change the pad loop bound:

```lua
for index = 1, Config.PAD_COUNT do
```

Leave the name as `"Pad" .. tostring(index)` and leave `table.insert` in order. Do not write a pad at index 0.

During Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["luau-basics"]).run()
```

Output should contain `TEST PASS luau_basics_pad_count`.
