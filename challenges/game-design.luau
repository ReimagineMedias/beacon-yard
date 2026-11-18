--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for an onboarding funnel tracker. The first step is joined,
-- and first_coin comes before drill_started. Each step logs once, with its
-- position in STEPS. Not part of the default suite. It reads only
-- work/onboarding_funnel.luau and records calls in a table, so it never
-- sends analytics (those throw in an unpublished place anyway).

type LogStep = (step: number, stepName: string) -> ()

local Funnel = require(script.Parent:WaitForChild("work"):WaitForChild("onboarding_funnel")) :: {
	STEPS: { string },
	new: (log: LogStep) -> { reach: (stepName: string) -> () },
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

type Call = {
	step: number,
	name: string,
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
	local steps = Funnel.STEPS
	local coinAt = table.find(steps, "first_coin")
	local drillAt = table.find(steps, "drill_started")
	expect(
		ctx,
		"funnel_steps",
		steps[1] == "joined" and coinAt ~= nil and drillAt ~= nil and coinAt < drillAt and #steps <= 10,
		"STEPS must start with joined and list first_coin before drill_started"
	)

	local calls: { Call } = {}
	local tracker = Funnel.new(function(step: number, stepName: string)
		table.insert(calls, { step = step, name = stepName })
	end)

	tracker.reach("joined")
	tracker.reach("first_coin")
	tracker.reach("first_coin")
	tracker.reach("dance")
	tracker.reach("joined")

	expect(ctx, "funnel_once", #calls == 2, string.format("expected 2 logs, got %d", #calls))
	local numbered = #calls >= 2
		and calls[1].step == 1
		and calls[1].name == "joined"
		and coinAt ~= nil
		and calls[2].step == coinAt
		and calls[2].name == "first_coin"
	expect(ctx, "funnel_numbers", numbered, "each log carries the step's position in STEPS")

	local other: { Call } = {}
	local second = Funnel.new(function(step: number, stepName: string)
		table.insert(other, { step = step, name = stepName })
	end)
	second.reach("first_coin")
	expect(
		ctx,
		"funnel_per_player",
		#other == 1 and other[1].name == "first_coin",
		"a second tracker (another player) must log its own first_coin"
	)

	print("TEST SUITE DONE")
end

return {
	name = "game-design",
	milestone = "m06-drone-wrench",
	run = run,
}
