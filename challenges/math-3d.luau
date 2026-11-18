--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the 3D math lesson. Not part of the default suite.
-- It reads the learner file work/math_3d.luau and checks each function
-- against numbers taken from the game: the coin's 12-stud pickup, the
-- wrench facing, and the drone's chase step. Stock returns wrong answers.
-- Pure math, so it runs from the command bar in edit mode or during Play.

type Math3D = {
	inRange: (a: Vector3, b: Vector3, range: number) -> boolean,
	flatDirection: (from: Vector3, to: Vector3) -> Vector3?,
	isFacing: (look: Vector3, from: Vector3, target: Vector3, minDot: number) -> boolean,
	chaseStep: (pos: Vector3, target: Vector3, speed: number, dt: number, stopDistance: number) -> Vector3,
	lerp: (a: Vector3, b: Vector3, t: number) -> Vector3,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function near(a: Vector3?, b: Vector3): boolean
	return a ~= nil and (a - b).Magnitude < 1e-3
end

local function check(M: Math3D, ctx: ChallengeCtx?)
	local origin = Vector3.new(0, 0, 0)

	expect(ctx, "math_range_edge", M.inRange(origin, Vector3.new(12, 0, 0), 12), "12 studs away is still in range")
	expect(
		ctx,
		"math_range_diagonal",
		M.inRange(origin, Vector3.new(6, 8, 0), 12) and not M.inRange(origin, Vector3.new(9, 12, 0), 12),
		"(6, 8, 0) is 10 studs away and (9, 12, 0) is 15. Use .Magnitude, not X alone."
	)
	expect(
		ctx,
		"math_range_outside",
		not M.inRange(origin, Vector3.new(12.01, 0, 0), 12),
		"12.01 studs is outside the coin range"
	)

	expect(
		ctx,
		"math_direction",
		near(M.flatDirection(Vector3.new(0, 4, 0), Vector3.new(3, 10, 4)), Vector3.new(0.6, 0, 0.8)),
		"from (0, 4, 0) to (3, 10, 4) the flat unit direction is (0.6, 0, 0.8)"
	)
	expect(
		ctx,
		"math_direction_same_spot",
		M.flatDirection(Vector3.new(5, 0, 5), Vector3.new(5, 9, 5)) == nil,
		"straight above has no flat direction. .Unit of a zero vector is NaN."
	)

	local look = Vector3.new(0, 0, -1)
	expect(
		ctx,
		"math_facing_front",
		M.isFacing(look, origin, Vector3.new(0, 0, -10), 0.5),
		"a target straight ahead has a dot product of 1"
	)
	expect(
		ctx,
		"math_facing_side_and_back",
		not M.isFacing(look, origin, Vector3.new(10, 0, 0), 0.5)
			and not M.isFacing(look, origin, Vector3.new(0, 0, 10), 0.5),
		"a target to the side has dot 0, and behind has dot -1"
	)
	expect(
		ctx,
		"math_facing_far",
		M.isFacing(look, origin, Vector3.new(0, 0, -200), 0.5),
		"distance does not change the angle. Use the unit direction."
	)

	expect(
		ctx,
		"math_chase_step",
		near(M.chaseStep(Vector3.new(0, 4, 0), Vector3.new(30, 0, 40), 12, 0.5, 3), Vector3.new(3.6, 4, 4.8)),
		"12 studs per second for half a second is 6 studs toward (30, 40), at the drone's own height"
	)
	expect(
		ctx,
		"math_chase_stop",
		near(M.chaseStep(Vector3.new(0, 4, 0), Vector3.new(0, 0, 4), 12, 0.5, 3), Vector3.new(0, 4, 1)),
		"the drone stops 3 studs short of the target instead of overshooting"
	)
	expect(
		ctx,
		"math_chase_inside_stop",
		near(M.chaseStep(Vector3.new(0, 4, 0), Vector3.new(0, 0, 2), 12, 0.5, 3), Vector3.new(0, 4, 0)),
		"already closer than the stop distance: do not move"
	)

	expect(
		ctx,
		"math_lerp",
		near(M.lerp(origin, Vector3.new(10, 20, 0), 0.25), Vector3.new(2.5, 5, 0))
			and near(M.lerp(origin, Vector3.new(10, 20, 0), 1), Vector3.new(10, 20, 0)),
		"a quarter of the way from (0, 0, 0) to (10, 20, 0) is (2.5, 5, 0)"
	)
end

local function run(ctx: ChallengeCtx?)
	local M = require(script.Parent:WaitForChild("work"):WaitForChild("math_3d")) :: Math3D
	check(M, ctx)
end

return {
	name = "math-3d",
	milestone = "m06-drone-wrench",
	run = run,
	check = check,
}
