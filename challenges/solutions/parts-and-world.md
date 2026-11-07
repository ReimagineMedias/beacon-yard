# Parts and the world, Level 3

Starts from `m06-drone-wrench`.

`anchoredPart` sets Anchored, Size, CFrame, and Material, then parents the part. CanCollide, CanQuery, and CanTouch stay at the defaults unless you set them. The shop prompt uses line of sight, so an awning over the shop has to stay out of queries and touches.

The world-building chapter already grades a part named Canopy. This chapter uses Awning so the two checks are not the same part.

In `src/server/MapBuilder.luau`, inside `MapBuilder.build`, after the bollard loop and before the `return`:

```lua
local awning = anchoredPart(
	"Awning",
	Vector3.new(8, 0.2, 6),
	CFrame.new(28, 7.2, 28),
	Color3.fromRGB(170, 210, 220),
	Enum.Material.Glass,
	yard
)
awning.CanCollide = false
awning.CanQuery = false
awning.CanTouch = false
```

The shop cube is at 28, 3, 28 and is 6 studs tall, so its top is y 6. The awning center is y 7.2. Color is not checked. Size, Material, the four flags, and the position are.

Sync, press Play, and wait for Yard. From the server:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["parts-and-world"])
challenge.run(nil)
```

Passing lines:

- `TEST PASS parts_awning`
- `TEST PASS parts_awning_flags`
- `TEST PASS parts_awning_size`
- `TEST PASS parts_awning_material`
- `TEST PASS parts_awning_place`

`parts_awning_material` fails while Material is anything other than Glass. `parts_awning_flags` fails if the part can fall, block a walk, eat a ray, or fire a touch.
