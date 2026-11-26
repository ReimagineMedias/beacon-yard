--!strict

-- Starts from m14-ship.
-- Level 3 check for the producing-a-live-game lesson: a roadmap cut to fit
-- and a launch verdict, as pure functions in work/launch_plan.luau. The
-- numbers are written by hand, so it needs no playtest, no Creator Hub
-- data and no published place. Not part of the default suite.

type Task = { name: string, days: number, must: boolean }
type Playtest = {
	players: number,
	returnedD1: number,
	returnedD7: number?,
	sessions: number,
	crashedSessions: number,
}
type Targets = { minPlayers: number, d1: number, d7: number?, maxCrashRate: number }

local Plan = require(script.Parent:WaitForChild("work"):WaitForChild("launch_plan")) :: {
	cut: (tasks: { Task }, capacityDays: number) -> { string }?,
	rate: (part: number, whole: number) -> number,
	verdict: (playtest: Playtest, targets: Targets) -> (string, { string }),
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

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

local function joined(list: { string }?): string
	if list == nil then
		return "nil"
	end
	return table.concat(list, ",")
end

-- Beacon Yard's 90-day roadmap from the lesson, in priority order.
local ROADMAP: { Task } = {
	{ name = "crash-fixes", days = 10, must = true },
	{ name = "guided-first-minute", days = 12, must = true },
	{ name = "scrap-rush-weekend", days = 8, must = true },
	{ name = "second-map", days = 30, must = false },
	{ name = "crew-invites", days = 9, must = false },
	{ name = "season-track", days = 25, must = false },
	{ name = "controller-polish", days = 6, must = false },
}

-- The targets written before the closed playtest.
local TARGETS: Targets = { minPlayers = 30, d1 = 0.25, d7 = 0.08, maxCrashRate = 0.02 }

return {
	name = "producing-a-live-game",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		-- Roadmap: the three musts take 30 days.
		local fit55 = Plan.cut(ROADMAP, 55)
		expect(
			ctx,
			"cut_skips_and_continues",
			joined(fit55) == "crash-fixes,guided-first-minute,scrap-rush-weekend,crew-invites,controller-polish",
			"55 days: the musts take 30, second-map (30) does not fit in 25, crew-invites (9) does, season-track (25) does not, controller-polish (6) does; got "
				.. joined(fit55)
		)
		local fit60 = Plan.cut(ROADMAP, 60)
		expect(
			ctx,
			"cut_exact_fit",
			joined(fit60) == "crash-fixes,guided-first-minute,scrap-rush-weekend,second-map",
			"60 days: second-map fills the 30 days left exactly, so nothing else fits; got " .. joined(fit60)
		)
		local fit30 = Plan.cut(ROADMAP, 30)
		expect(
			ctx,
			"cut_musts_only",
			joined(fit30) == "crash-fixes,guided-first-minute,scrap-rush-weekend",
			"30 days hold the musts and nothing else; got " .. joined(fit30)
		)
		expect(
			ctx,
			"cut_musts_too_big",
			Plan.cut(ROADMAP, 29) == nil,
			"29 days cannot hold 30 days of musts, so the answer is nil"
		)
		local mustLate: { Task } = {
			{ name = "polish", days = 5, must = false },
			{ name = "fix-saves", days = 8, must = true },
		}
		expect(
			ctx,
			"cut_must_reserved_first",
			joined(Plan.cut(mustLate, 10)) == "fix-saves",
			"a must later in the list still gets its days before any other task; got " .. joined(Plan.cut(mustLate, 10))
		)
		expect(ctx, "cut_empty", joined(Plan.cut({}, 10)) == "", "an empty roadmap keeps nothing")

		-- Rates.
		expect(ctx, "rate_quarter", near(Plan.rate(10, 40), 0.25), "10 of 40 is 0.25")
		expect(ctx, "rate_empty", near(Plan.rate(0, 0), 0), "nothing out of nothing is 0, not NaN")

		-- Verdicts.
		local few, fewWhy =
			Plan.verdict({ players = 20, returnedD1 = 10, returnedD7 = 5, sessions = 60, crashedSessions = 0 }, TARGETS)
		expect(
			ctx,
			"verdict_too_few",
			few == "not enough data" and joined(fewWhy) == "players",
			"20 players is under the 30 the plan asked for; got " .. few .. " " .. joined(fewWhy)
		)
		local early, earlyWhy =
			Plan.verdict({ players = 40, returnedD1 = 14, sessions = 120, crashedSessions = 1 }, TARGETS)
		expect(
			ctx,
			"verdict_d7_unknown",
			early == "not enough data" and joined(earlyWhy) == "d7",
			"the plan has a D7 target and the week is not over; got " .. early .. " " .. joined(earlyWhy)
		)
		local good, goodWhy = Plan.verdict(
			{ players = 40, returnedD1 = 14, returnedD7 = 4, sessions = 120, crashedSessions = 1 },
			TARGETS
		)
		expect(
			ctx,
			"verdict_go",
			good == "go" and #goodWhy == 0,
			"D1 0.35, D7 0.10 and 1 crash in 120 sessions meet every target; got " .. good .. " " .. joined(goodWhy)
		)
		local crashy, crashyWhy = Plan.verdict(
			{ players = 40, returnedD1 = 14, returnedD7 = 4, sessions = 120, crashedSessions = 5 },
			TARGETS
		)
		expect(
			ctx,
			"verdict_crash",
			crashy == "no-go" and joined(crashyWhy) == "crash",
			"5 crashes in 120 sessions is above 0.02; got " .. crashy .. " " .. joined(crashyWhy)
		)
		local bad, badWhy =
			Plan.verdict({ players = 40, returnedD1 = 8, returnedD7 = 2, sessions = 120, crashedSessions = 5 }, TARGETS)
		expect(
			ctx,
			"verdict_all_reasons",
			bad == "no-go" and joined(badWhy) == "crash,d1,d7",
			"every failed target is listed, in the order crash, d1, d7; got " .. bad .. " " .. joined(badWhy)
		)
		local edge, edgeWhy = Plan.verdict(
			{ players = 40, returnedD1 = 10, returnedD7 = 4, sessions = 100, crashedSessions = 2 },
			TARGETS
		)
		expect(
			ctx,
			"verdict_edges_pass",
			edge == "go" and #edgeWhy == 0,
			"D1 exactly 0.25 is not below the target, and a crash rate of exactly 0.02 is not above it; got "
				.. edge
				.. " "
				.. joined(edgeWhy)
		)
		local noWeek, noWeekWhy = Plan.verdict(
			{ players = 40, returnedD1 = 14, sessions = 120, crashedSessions = 1 },
			{ minPlayers = 30, d1 = 0.25, maxCrashRate = 0.02 }
		)
		expect(
			ctx,
			"verdict_no_d7_target",
			noWeek == "go" and #noWeekWhy == 0,
			"a plan with no D7 target does not wait for D7; got " .. noWeek .. " " .. joined(noWeekWhy)
		)
	end,
}
