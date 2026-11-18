# 3D math, Level 3

Starts from `m06-drone-wrench`.

Fill in `challenges/work/math_3d.luau`. Every function is a few lines of vector math, and each one is math the game already runs:

- `inRange` is the coin's check in `CoinService`: `(rootPart.Position - coin.Position).Magnitude > 12` refuses a payout.
- `flatDirection` and `chaseStep` are `moveDrone` in `DroneService`: flatten the offset, take `.Unit`, move `DRONE_SPEED * dt`, stop `STOP_DISTANCE` short.
- `isFacing` is a dot product of two unit vectors. The wrench does not use one (it casts a ray), but a facing check is the cheap test a server can run before it trusts a hit.
- `lerp` is `a + (b - a) * t`. In Studio, `a:Lerp(b, t)` does the same.

```lua
--!strict

local Math3D = {}

function Math3D.inRange(a: Vector3, b: Vector3, range: number): boolean
	return (b - a).Magnitude <= range
end

function Math3D.flatDirection(from: Vector3, to: Vector3): Vector3?
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 1e-6 then
		return nil
	end
	return flat.Unit
end

function Math3D.isFacing(look: Vector3, from: Vector3, target: Vector3, minDot: number): boolean
	local offset = target - from
	if offset.Magnitude < 1e-6 then
		return false
	end
	return look.Unit:Dot(offset.Unit) >= minDot
end

function Math3D.chaseStep(pos: Vector3, target: Vector3, speed: number, dt: number, stopDistance: number): Vector3
	local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	local distance = flat.Magnitude
	if distance <= stopDistance then
		return pos
	end
	local travel = math.min(speed * dt, distance - stopDistance)
	return pos + flat.Unit * travel
end

function Math3D.lerp(a: Vector3, b: Vector3, t: number): Vector3
	return a + (b - a) * t
end

return Math3D
```

Two traps the test catches:

- Comparing only `X` (or `X` and `Z`) instead of `.Magnitude` passes the edge case and fails the diagonal one.
- `.Unit` of a zero vector is not a direction. Return `nil` (or stay put) before you divide by zero.

Run it from the command bar, in edit mode or during Play:

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["math-3d"])
challenge.run(nil)
```

Passing lines: `TEST PASS math_range_edge`, `math_range_diagonal`, `math_range_outside`, `math_direction`, `math_direction_same_spot`, `math_facing_front`, `math_facing_side_and_back`, `math_facing_far`, `math_chase_step`, `math_chase_stop`, `math_chase_inside_stop` and `math_lerp`. The stock file fails eight of the twelve.
