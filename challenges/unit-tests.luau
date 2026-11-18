--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Unit tests for unit_tests_work.luau.
-- Every case is a pure call: no Play session, no character, no DataStore.
-- The same cases are written as Jest describe/it blocks in the unit-tests
-- lesson; this file uses the challenge expect so it runs without packages.

local Rules = require(script.Parent:WaitForChild("unit_tests_work")) :: {
	trySpend: (balance: number, amount: number) -> (boolean, number),
	healthAfterHits: (maxHealth: number, damage: number, hits: number) -> number,
	nextPhase: (phase: string, event: string) -> string,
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

local function spend(balance: number, amount: number): string
	local ok, after = Rules.trySpend(balance, amount)
	return tostring(ok) .. " " .. tostring(after)
end

return {
	name = "unit-tests",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(
			ctx,
			"spend_enough",
			spend(80, 25) == "true 55",
			"80 minus a 25 speed upgrade should leave 55, got " .. spend(80, 25)
		)
		expect(
			ctx,
			"spend_exact",
			spend(40, 40) == "true 0",
			"exactly 40 coins buys the 40 shield, got " .. spend(40, 40)
		)
		expect(ctx, "spend_short", spend(24, 25) == "false 24", "24 coins cannot buy a 25 item, got " .. spend(24, 25))
		expect(ctx, "spend_zero", spend(50, 0) == "false 50", "a zero spend is refused, got " .. spend(50, 0))
		expect(
			ctx,
			"spend_negative",
			spend(50, -10) == "false 50",
			"a negative spend must not add coins, got " .. spend(50, -10)
		)

		local one = Rules.healthAfterHits(100, 34, 1)
		expect(ctx, "hits_one", one == 66, "one wrench hit should leave 66, got " .. tostring(one))
		local two = Rules.healthAfterHits(100, 34, 2)
		expect(ctx, "hits_two", two == 32, "two wrench hits should leave 32, got " .. tostring(two))
		local three = Rules.healthAfterHits(100, 34, 3)
		expect(ctx, "hits_floor", three == 0, "three hits go past 0 and should read 0, got " .. tostring(three))

		expect(ctx, "phase_start", Rules.nextPhase("Idle", "start") == "Active", "Idle plus start is Active")
		expect(
			ctx,
			"phase_active_up",
			Rules.nextPhase("Active", "timeUp") == "Cooldown",
			"Active plus timeUp is Cooldown"
		)
		local afterCooldown = Rules.nextPhase("Cooldown", "timeUp")
		expect(ctx, "phase_cooldown_up", afterCooldown == "Idle", "Cooldown plus timeUp is Idle, got " .. afterCooldown)
		expect(
			ctx,
			"phase_start_ignored",
			Rules.nextPhase("Active", "start") == "Active",
			"a second start during Active changes nothing"
		)
		expect(ctx, "phase_idle_timeup", Rules.nextPhase("Idle", "timeUp") == "Idle", "timeUp in Idle changes nothing")
	end,
}
