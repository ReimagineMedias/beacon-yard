# Performance challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/performance_work.luau`. The crystal rate is not multiplied. Each pad is.

```lua
function Work.particlesPerSecond(crystalRate: number, padCount: number, padRate: number, lampRate: number): number
	return crystalRate + padCount * padRate + lampRate
end
```

`particlesPerSecond(10, 6, 4, 8)` is 42. One pad is 22. A lamp with no pads and no crystal is 8.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges.performance)
challenge.run(nil)
```

`TEST PASS yard_particles`, `one_pad`, and `lamp_only` are the lines.
