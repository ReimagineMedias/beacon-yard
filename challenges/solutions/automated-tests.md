# Automated tests challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/automated_tests_work.luau`. Leave `challenges/automated-tests.luau` alone.

The suite treats a shield hold as "health did not drop by a drone strike":

```lua
function Work.shieldHeld(beforeHealth: number, afterHealth: number): boolean
	return afterHealth > beforeHealth - 5
end
```

A heal of 1 or 2 passes. An equal reading passes. A drop of 15 fails. A drop of exactly 5 fails, because the compare is `>` and not `>=`.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["automated-tests"])
challenge.run(nil)
```

Look for `TEST PASS shield_equal`, `shield_heal_1`, `shield_heal_2`, `shield_full`, `shield_drop_4`, `shield_drone_hit`, and `shield_drop_5`.
