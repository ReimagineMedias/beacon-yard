--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the 3D math challenge. Fill in each function.
-- Do not edit math-3d.luau. The coin, the wrench and the drone use the
-- same math in CoinService, CombatService and DroneService.

local Math3D = {}

-- True when b is at most `range` studs from a. The coin pays only when
-- the character's root is within 12 studs.
function Math3D.inRange(a: Vector3, b: Vector3, range: number): boolean
	return false
end

-- The unit direction from `from` to `to`, flattened onto the ground
-- (Y is 0). Returns nil when the two points are on top of each other.
function Math3D.flatDirection(from: Vector3, to: Vector3): Vector3?
	return nil
end

-- True when `target` is in front of something at `from` that faces `look`:
-- the dot product of `look` and the unit direction to the target is at
-- least `minDot`.
function Math3D.isFacing(look: Vector3, from: Vector3, target: Vector3, minDot: number): boolean
	return false
end

-- One drone step: move along the ground toward `target` by speed * dt,
-- but never closer than `stopDistance`. Keep the drone's own Y.
function Math3D.chaseStep(pos: Vector3, target: Vector3, speed: number, dt: number, stopDistance: number): Vector3
	return pos
end

-- The point a fraction `t` of the way from a to b.
function Math3D.lerp(a: Vector3, b: Vector3, t: number): Vector3
	return a
end

return Math3D
