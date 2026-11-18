--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the npc-pathfinding lesson: the scrap crawler's state
-- table and its re-path throttle. Pure Luau; it needs no crawler in the
-- place. Not part of the default suite. Asserts npc_pathfinding_work.

type Facts = { stunned: boolean, targetDistance: number?, pathFailed: boolean }

local Work = require(script.Parent:WaitForChild("npc_pathfinding_work")) :: {
	nextState: (state: string, facts: Facts) -> string,
	shouldRepath: (now: number, lastPathAt: number, targetMoved: number, blockedAhead: boolean) -> boolean,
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

local function state(from: string, stunned: boolean, distance: number?, failed: boolean): string
	return Work.nextState(from, { stunned = stunned, targetDistance = distance, pathFailed = failed })
end

return {
	name = "npc-pathfinding",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local got = state("Idle", false, nil, false)
		expect(ctx, "idle_without_target", got == "Idle", "no target should stay Idle, got " .. got)

		got = state("Idle", false, 20, false)
		expect(ctx, "chase_in_sight", got == "Chase", "a target 20 studs away should be chased, got " .. got)

		got = state("Idle", false, 60, false)
		expect(ctx, "ignore_far", got == "Idle", "a target 60 studs away is out of sight, got " .. got)

		got = state("Chase", false, 3, false)
		expect(ctx, "attack_in_range", got == "Attack", "a target 3 studs away should be attacked, got " .. got)

		got = state("Attack", true, 2, false)
		expect(ctx, "stun_overrides", got == "Stunned", "a stun beats every other rule, got " .. got)

		got = state("Stunned", false, 20, false)
		expect(ctx, "stun_recovers", got == "Idle", "a finished stun goes back to Idle first, got " .. got)

		got = state("Chase", false, 20, true)
		expect(ctx, "give_up_on_failed_path", got == "Idle", "no path means give up and go Idle, got " .. got)

		expect(ctx, "repath_blocked", Work.shouldRepath(1.0, 0.9, 0, true), "a block ahead re-paths at once")
		expect(
			ctx,
			"repath_throttled",
			not Work.shouldRepath(1.0, 0.9, 10, false),
			"0.1 seconds after the last path is too soon, even if the target moved"
		)
		expect(
			ctx,
			"repath_target_moved",
			Work.shouldRepath(2.0, 1.0, 6, false),
			"a 6-stud move after 1 second should re-path"
		)
		expect(ctx, "repath_idle", not Work.shouldRepath(5.0, 1.0, 2, false), "a 2-stud move is not worth a new path")
	end,
}
