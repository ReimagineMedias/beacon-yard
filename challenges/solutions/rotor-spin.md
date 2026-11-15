# Rigging, level 2: a hurt drone's rotors race

Starts from `m13-art-pass`.

The check is `challenges/rotor-spin.luau`. Run it on the client, the same way as `tests/client.luau`:

```lua
require(game.ReplicatedStorage.GameTests.challenges["rotor-spin"]).run(nil)
```

The rotors are joints, and `RotorClient` turns them by setting `Transform` every frame. How fast is one pure function, `speedFor`, so the change is there plus one read of the drone's health.

1. In `src/client/RotorClient.luau`, give `speedFor` a health ratio. Stunned and reduced motion return first, as before:

```lua
function RotorClient.speedFor(stunned: boolean, reducedMotion: boolean, healthRatio: number): number
	if stunned then
		return Config.ROTOR_STUNNED_SPEED
	end
	if reducedMotion then
		return Config.ROTOR_REDUCED_SPEED
	end
	local hurt = 1 - math.clamp(healthRatio, 0, 1)
	return Config.ROTOR_SPIN_SPEED * (1 + hurt)
end
```

2. In `step`, read the ratio from the root's `Health` attribute, which the server writes and which replicates:

```lua
local health = root:GetAttribute("Health")
local ratio = if typeof(health) == "number" then health / 100 else 1
rig.angle = (rig.angle + RotorClient.speedFor(isStunned(root), reduced, ratio) * dt) % (2 * math.pi)
```

The 100 is `Config.DRONE_MAX_HEALTH`. Add it to the `Config` cast at the top and use the name instead of the number.

Reduced motion still wins over health. A player who asked for less motion should not get faster spinning when the drone is hurt.
