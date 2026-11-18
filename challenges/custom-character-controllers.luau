--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a server-side movement sanity check. It uses the real
-- walk speeds from Config: 16 by default, 24 with the Speed upgrade.
-- Not part of the default suite. It reads only Config and
-- work/move_check.luau, so it runs from the command bar in Edit or Play.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	WALK_SPEED: number,
	BOOST_SPEED: number,
}

local MoveCheck = require(script.Parent:WaitForChild("work"):WaitForChild("move_check")) :: {
	isPlausible: (fromPos: Vector3, toPos: Vector3, dt: number, walkSpeed: number) -> boolean,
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

local function run(ctx: ChallengeCtx?)
	local walk = Config.WALK_SPEED
	local boost = Config.BOOST_SPEED
	local origin = Vector3.new(-30, 3, 0)

	expect(
		ctx,
		"move_walk",
		MoveCheck.isPlausible(origin, origin + Vector3.new(walk, 0, 0), 1, walk),
		"a full second of walking at WALK_SPEED was rejected"
	)
	expect(
		ctx,
		"move_speed_hack",
		not MoveCheck.isPlausible(origin, origin + Vector3.new(boost, 0, 0), 1, walk),
		"BOOST_SPEED studs in one second was accepted for a player without the upgrade"
	)
	expect(
		ctx,
		"move_boost_owned",
		MoveCheck.isPlausible(origin, origin + Vector3.new(0, 0, boost), 1, boost),
		"BOOST_SPEED studs in one second was rejected for a player who owns Speed"
	)
	expect(
		ctx,
		"move_falling",
		MoveCheck.isPlausible(origin + Vector3.new(0, 60, 0), origin, 1, walk),
		"a straight fall of 60 studs was rejected; only horizontal distance counts"
	)
	expect(
		ctx,
		"move_jitter",
		MoveCheck.isPlausible(origin, origin + Vector3.new(0.5, 0, 0.5), 0, walk),
		"half a stud of jitter with no time passed was rejected; allow the slack"
	)
	expect(
		ctx,
		"move_teleport",
		not MoveCheck.isPlausible(origin, origin + Vector3.new(200, 0, 0), 0.1, walk),
		"200 studs in a tenth of a second was accepted"
	)
	local nan = 0 / 0
	expect(
		ctx,
		"move_nan",
		not MoveCheck.isPlausible(origin, Vector3.new(nan, 3, 0), 1, walk),
		"a NaN position was accepted"
	)
	expect(
		ctx,
		"move_infinite",
		not MoveCheck.isPlausible(origin, Vector3.new(math.huge, 3, 0), 1, walk),
		"an infinite position was accepted"
	)

	print("TEST SUITE DONE")
end

return {
	name = "custom-character-controllers",
	milestone = "m06-drone-wrench",
	run = run,
}
