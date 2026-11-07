--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts automated_tests_work.shieldHeld.

local Work = require(script.Parent:WaitForChild("automated_tests_work")) :: {
	shieldHeld: (beforeHealth: number, afterHealth: number) -> boolean,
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

return {
	name = "automated-tests",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(ctx, "shield_equal", Work.shieldHeld(85, 85), "unchanged health should hold")
		expect(ctx, "shield_heal_1", Work.shieldHeld(85, 86), "a 1 point heal should hold")
		expect(ctx, "shield_heal_2", Work.shieldHeld(85, 87), "a 2 point heal should hold")
		expect(ctx, "shield_full", Work.shieldHeld(100, 100), "full health with no hit should hold")
		expect(ctx, "shield_drop_4", Work.shieldHeld(90, 86), "a drop of 4 stays above before - 5")
		expect(ctx, "shield_drone_hit", Work.shieldHeld(85, 70) == false, "a drop of 15 is a drone hit and must fail")
		expect(
			ctx,
			"shield_drop_5",
			Work.shieldHeld(90, 85) == false,
			"the suite uses health > before - 5, so a drop of 5 fails"
		)
	end,
}
