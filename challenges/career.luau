--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts career_work.luau with the worked
-- example from Roblox's group payouts page and the published DevEx numbers,
-- passed in as arguments so a rate change never breaks the test.

local Work = require(script.Parent:WaitForChild("career_work")) :: {
	splitValid: (split: { [string]: number }) -> boolean,
	distribute: (
		earned: number,
		gameSplit: { [string]: number },
		groupSplit: { [string]: number }
	) -> ({ [string]: number }, number),
	devexUsd: (requestRobux: number, rate: number, minRobux: number) -> number?,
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

local function near(a: number?, b: number): boolean
	return a ~= nil and math.abs(a - b) < 1e-6
end

return {
	name = "career",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(ctx, "valid_ok", Work.splitValid({ a = 40, b = 30, c = 10 }) == true, "40 + 30 + 10 fits in 100")
		expect(ctx, "valid_full", Work.splitValid({ a = 60, b = 40 }) == true, "exactly 100 is allowed")
		expect(ctx, "valid_over", Work.splitValid({ a = 60, b = 50 }) == false, "110 percent cannot be paid")
		expect(ctx, "valid_zero_share", Work.splitValid({ a = 50, b = 0 }) == false, "a member with 0 is not a member")
		expect(ctx, "valid_empty", Work.splitValid({}) == false, "an empty split pays nobody")

		local paid, balance = Work.distribute(1000, { a = 40, b = 30, c = 10 }, { a = 20, b = 20, c = 10 })
		expect(
			ctx,
			"laser_maze_members",
			near(paid.a, 440) and near(paid.b, 340) and near(paid.c, 120),
			string.format(
				"expected 440, 340 and 120, got %s, %s and %s",
				tostring(paid.a),
				tostring(paid.b),
				tostring(paid.c)
			)
		)
		expect(ctx, "laser_maze_balance", near(balance, 100), "100 Robux stay in the group, got " .. tostring(balance))

		local solo, soloBalance = Work.distribute(1000, { a = 50 }, {})
		expect(
			ctx,
			"no_group_split",
			near(solo.a, 500) and near(soloBalance, 500),
			"with no group split the other half stays in the group, got " .. tostring(soloBalance)
		)

		local zero, zeroBalance = Work.distribute(0, { a = 50 }, { a = 10 })
		expect(ctx, "nothing_earned", near(zero.a or 0, 0) and near(zeroBalance, 0), "0 earned pays 0")

		expect(
			ctx,
			"devex_minimum",
			near(Work.devexUsd(30000, 0.0038, 30000), 114),
			"30000 Robux at 0.0038 is 114 dollars"
		)
		expect(
			ctx,
			"devex_below",
			Work.devexUsd(29999, 0.0038, 30000) == nil,
			"29999 is below the 30000 minimum, so there is no request"
		)
		expect(
			ctx,
			"devex_other_rate",
			near(Work.devexUsd(60000, 0.0054, 30000), 324),
			"60000 at 0.0054 is 324 dollars"
		)
	end,
}
