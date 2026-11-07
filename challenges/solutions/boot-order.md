# Boot order, level 3

Starts from `m06-drone-wrench`.

The wrench start has to sit before `MapBuilder.build`. Mark that spot on the live server so a test can see it. The attribute does not move the call. You do.

In `src/server/init.server.luau`, keep this order:

```lua
CombatService.start()
workspace:SetAttribute("WrenchBeforeMap", true)
local map = MapBuilder.build()
```

`CombatService.start` still parents the Wrench into StarterPack. The test looks for that tool as well as the attribute.

During Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["boot-order"]).run()
```

Output should contain `TEST PASS boot_wrench_before_map`.
