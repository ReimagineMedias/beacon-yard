--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the objects lesson (oop). Not part of the default suite.
-- Run during Play, server or client:
--   require(game.ReplicatedStorage.GameTests.challenges.oop).run()
-- Checks the Cooldown class in oop_work.luau. Pure Luau: it reads no
-- game state, so the command bar works too.

type CooldownObject = {
	gap: number,
	last: number?,
	ready: (self: CooldownObject, now: number) -> boolean,
	use: (self: CooldownObject, now: number) -> boolean,
}

type CooldownClass = {
	new: (gap: number) -> CooldownObject,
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
	local Cooldown = require(script.Parent:WaitForChild("oop_work")) :: any
	local made, a = pcall(Cooldown.new, 0.4)
	if not made then
		expect(ctx, "oop_new", false, "Cooldown.new(0.4) failed: " .. tostring(a))
		return
	end
	local b = Cooldown.new(0.4)
	local first = a :: CooldownObject
	local second = b :: CooldownObject

	expect(ctx, "oop_new", typeof(a) == "table" and first.gap == 0.4, "new(0.4) should return a table with gap 0.4")
	expect(ctx, "oop_metatable", getmetatable(a :: any) == Cooldown, "objects should use Cooldown as their metatable")
	expect(
		ctx,
		"oop_shared_methods",
		rawget(a :: any, "use") == nil and rawget(a :: any, "ready") == nil and first.use == second.use,
		"use and ready should live on Cooldown, not be copied onto each object"
	)
	expect(ctx, "oop_first_use", first:use(10) == true, "the first use is allowed")
	expect(ctx, "oop_too_soon", first:use(10.2) == false, "a use 0.2 s later is refused")
	expect(ctx, "oop_ready_no_record", first:ready(10.39) == false, "ready is false before the gap is over")
	expect(ctx, "oop_gap_over", first:use(10.4) == true, "a use exactly gap seconds later is allowed")
	expect(ctx, "oop_refused_not_recorded", first:use(10.6) == false, "the gap restarts from the last allowed use")
	expect(ctx, "oop_ready_after", first:ready(10.8) == true, "ready is true once the gap has passed again")
	expect(ctx, "oop_independent", second:use(10.2) == true, "a second cooldown has its own state")
end

return {
	name = "oop",
	milestone = "m06-drone-wrench",
	run = run,
}
