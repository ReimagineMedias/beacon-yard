--!strict

-- Starts from m14-ship.
-- Level 3 check for the ftue lesson. Reads only work/ftue_machine.luau:
-- five-step FTUE state machine, monotonic progress, returning-player skip,
-- timed hint delay on step 3, and funnel leak detection.

type CueKind = "none" | "pad_beam" | "beacon_beam" | "wrench_hint" | "shop_highlight"

type StepCount = {
	step: string,
	players: number,
}

local Ftue = require(script.Parent:WaitForChild("work"):WaitForChild("ftue_machine")) :: {
	STEPS: { string },
	COMPLETE_STEP: number,
	stepIndex: (stepName: string) -> number,
	shouldSkip: (savedStep: number) -> boolean,
	advance: (savedStep: number, stepName: string) -> (number, boolean),
	activeCue: (savedStep: number, elapsedSeconds: number, hintDelay: number) -> CueKind,
	biggestLeak: (funnel: { StepCount }) -> (string?, number),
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

local function approx(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

local function run(ctx: ChallengeCtx?)
	expect(
		ctx,
		"step_indices",
		Ftue.stepIndex("Joined") == 1
			and Ftue.stepIndex("FirstCoin") == 2
			and Ftue.stepIndex("StartedDrill") == 3
			and Ftue.stepIndex("SurvivedDrill") == 4
			and Ftue.stepIndex("FirstPurchase") == 5
			and Ftue.stepIndex("Unknown") == 0,
		"stepIndex returns 1..5 for Analytics.luau's onboarding steps and 0 for unknown names"
	)

	expect(
		ctx,
		"returning_player_skip",
		not Ftue.shouldSkip(0) and not Ftue.shouldSkip(4) and Ftue.shouldSkip(5) and Ftue.shouldSkip(7),
		"returning players at or past COMPLETE_STEP skip the FTUE"
	)

	local nextStep, logged = Ftue.advance(1, "FirstCoin")
	expect(ctx, "advance_forward", nextStep == 2 and logged, "moving from step 1 to FirstCoin advances to 2 and logs")

	local skippedStep, skippedLogged = Ftue.advance(1, "StartedDrill")
	expect(
		ctx,
		"advance_allows_skip_forward",
		skippedStep == 3 and skippedLogged,
		"a player who starts a drill before grabbing a coin still advances monotonically to step 3"
	)

	local backStep, backLogged = Ftue.advance(3, "FirstCoin")
	local sameStep, sameLogged = Ftue.advance(3, "StartedDrill")
	local badStep, badLogged = Ftue.advance(3, "NotAStep")
	expect(
		ctx,
		"advance_rejects_back_repeat_unknown",
		backStep == 3 and not backLogged and sameStep == 3 and not sameLogged and badStep == 3 and not badLogged,
		"earlier, repeated and unknown steps never move the step backward or log again"
	)

	expect(
		ctx,
		"cues_by_step",
		Ftue.activeCue(1, 0, 10) == "pad_beam"
			and Ftue.activeCue(2, 0, 10) == "beacon_beam"
			and Ftue.activeCue(4, 0, 10) == "shop_highlight",
		"steps 1, 2 and 4 show their visual cues immediately"
	)

	expect(
		ctx,
		"timed_hint_on_drill",
		Ftue.activeCue(3, 4, 10) == "none"
			and Ftue.activeCue(3, 9.9, 10) == "none"
			and Ftue.activeCue(3, 10, 10) == "wrench_hint"
			and Ftue.activeCue(3, 18, 10) == "wrench_hint",
		"step 3 waits until elapsedSeconds reaches hintDelay before showing wrench_hint"
	)

	expect(
		ctx,
		"cues_off_for_veteran_or_unloaded",
		Ftue.activeCue(5, 30, 10) == "none" and Ftue.activeCue(0, 30, 10) == "none",
		"completed and unloaded profiles show no FTUE cue"
	)

	local leakStep, leakRate = Ftue.biggestLeak({
		{ step = "Joined", players = 1000 },
		{ step = "FirstCoin", players = 850 },
		{ step = "StartedDrill", players = 425 },
		{ step = "SurvivedDrill", players = 340 },
		{ step = "FirstPurchase", players = 238 },
	})
	expect(
		ctx,
		"biggest_leak_finds_worst_drop",
		leakStep == "StartedDrill" and approx(leakRate, 0.5),
		"StartedDrill dropped 50% (850 to 425), the largest step-to-step leak"
	)

	local emptyStep, emptyRate = Ftue.biggestLeak({ { step = "Joined", players = 500 } })
	expect(
		ctx,
		"biggest_leak_single_step",
		emptyStep == nil and emptyRate == 0,
		"a funnel with fewer than 2 steps reports no leak"
	)

	print("TEST SUITE DONE")
end

return {
	name = "ftue",
	milestone = "m14-ship",
	run = run,
}
