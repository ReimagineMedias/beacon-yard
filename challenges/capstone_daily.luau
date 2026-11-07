--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Capstone project: daily grant.

local Daily = require(script.Parent:WaitForChild("work"):WaitForChild("capstone_daily")) :: {
	grant: (
		profile: { coins: number, lastDaily: number },
		now: number,
		interval: number,
		amount: number
	) -> number,
	writeName: () -> string,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

type Profile = { coins: number, lastDaily: number }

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
	name = "capstone-daily",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local profile: Profile = { coins = 0, lastDaily = 0 }
		local first = Daily.grant(profile, 1000, 86400, 10)
		expect(ctx, "daily_first", first == 10 and profile.coins == 10, "the first grant pays 10")
		local second = Daily.grant(profile, 1001, 86400, 10)
		expect(
			ctx,
			"daily_once",
			second == 0 and profile.coins == 10,
			"a second call inside the interval pays 0, coins " .. tostring(profile.coins)
		)
		local third = Daily.grant(profile, 1000 + 86400, 86400, 10)
		expect(
			ctx,
			"daily_after_interval",
			third == 10 and profile.coins == 20,
			"the interval has elapsed, so the grant pays again"
		)
		expect(ctx, "daily_update_async", Daily.writeName() == "UpdateAsync", "writeName is " .. Daily.writeName())
	end,
}
