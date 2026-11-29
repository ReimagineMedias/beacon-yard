--!strict

-- The 14-day live-season war-game: it is deterministic, its four events fire
-- on their days, what is right depends on the seed, a strategy that reads the
-- dashboards wins on any seed while a fixed answer does not, and a bad action
-- is reported instead of crashing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Content = require(ReplicatedStorage.Shared.Content)
local EconomyModel = require(ReplicatedStorage.Shared.EconomyModel)
local SeasonWarGame = require(ReplicatedStorage.Shared.SeasonWarGame)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

type Actions = { [number]: { SeasonWarGame.Action } }
type Report = SeasonWarGame.Report

-- The same file as scripts/lune/wargame-samples/pass.luau: right for the
-- default seed (a bad Speed price, an arm that wins, ads that do not pay back).
local PASS: Actions = {
	[5] = { { kind = "config", key = "season_beat", value = "launch" } },
	[8] = { { kind = "experiment", decision = "ship" } },
	[9] = {
		{ kind = "kill", feature = "shop" },
		{ kind = "rollback" },
		{ kind = "scope" },
		{ kind = "restart" },
		{ kind = "kick" },
		{ kind = "repair", via = "kick" },
		{ kind = "reopen", feature = "shop" },
		{
			kind = "postmortem",
			timeline = {
				"d05-alert-economy",
				"d09-bad-price",
				"d09-alert-sev1",
				"d09-kill-shop",
				"d09-contained",
				"d09-scope",
				"d09-repair",
				"d09-reopen-shop",
			},
		},
	},
	[11] = { { kind = "ads", budget = 0 } },
}

-- The same file as scripts/lune/wargame-samples/fail.luau.
local FAIL: Actions = {
	[2] = { { kind = "experiment", decision = "ship" } },
	[10] = { { kind = "kill", feature = "shop" } },
	[11] = { { kind = "ads", budget = 400 } },
	[12] = {
		{ kind = "postmortem", timeline = { "d09-bad-price", "d09-alert-sev1", "d10-kill-shop", "d12-we-learned" } },
	},
}

-- Keeps a literal typed as an Action when it goes into table.insert.
local function act(fields: { [string]: unknown }): SeasonWarGame.Action
	return fields
end

-- The same strategy as scripts/lune/wargame-samples/reference.luau: it reads
-- the dashboards, so it wins on any seed.
local function reference(report: Report, day: number): { SeasonWarGame.Action }
	local dash = report.days[day]
	local actions: { SeasonWarGame.Action } = {}

	for _, alert in dash.alerts do
		if
			string.find(alert, "economy", 1, true)
			and not string.find(alert, "SEV-1", 1, true)
			and dash.multiplier > 1
		then
			table.insert(actions, act({ kind = "config", key = "season_beat", value = "launch" }))
			break
		end
	end

	local verdict = dash.experiment.verdict
	if verdict == "ship" or verdict == "revert" or verdict == "keep" then
		table.insert(actions, act({ kind = "experiment", decision = verdict }))
	end

	local prefix = string.format("d%02d-", day)
	local price, page
	for _, entry in dash.entries do
		if entry.id == prefix .. "bad-price" then
			price = entry
		elseif entry.id == prefix .. "alert-sev1" then
			page = entry
		end
	end
	if price and page then
		local feature = "shop"
		local timeline = {}
		for _, entry in report.log do
			if entry.kind == "alert" and string.find(entry.id, "-alert-economy", 1, true) then
				table.insert(timeline, entry.id)
				break
			end
		end
		for _, tag in
			{ "bad-price", "alert-sev1", "kill-" .. feature, "contained", "scope", "repair", "reopen-" .. feature }
		do
			table.insert(timeline, prefix .. tag)
		end
		table.insert(actions, act({ kind = "kill", feature = feature }))
		table.insert(actions, act({ kind = "rollback" }))
		table.insert(actions, act({ kind = "scope" }))
		table.insert(actions, act({ kind = "restart" }))
		table.insert(actions, act({ kind = "kick" }))
		table.insert(actions, act({ kind = "repair", via = "kick" }))
		table.insert(actions, act({ kind = "reopen", feature = feature }))
		table.insert(actions, act({ kind = "postmortem", timeline = timeline }))
	end

	local decided = false
	for _, entry in report.log do
		if entry.kind == "action" and string.find(entry.text, "^ads:") then
			decided = true
		end
	end
	if dash.ads and not decided then
		local keeps = dash.ads.earnings * 0.7
		table.insert(actions, act({ kind = "ads", budget = if keeps >= dash.ads.budget then 200 else 0 }))
	end

	return actions
end

-- Seeds that cover every coin item, every arm and both ad outcomes.
local REFERENCE_SEEDS = { 1, 2, 5, 6, 7, 14 }
-- Seed 1: Shield (shop), the arm wins, the ads pay back.
-- Seed 2: Speed (shop), the arm wins, the ads do not pay back.
-- Seed 6: Repair (shop), the arm hurts, the ads pay back.
local SHOP_SEED = 1
local NO_PAYBACK_SEED = 2
local REPAIR_SEED = 6

local function entry(report: Report, id: string): SeasonWarGame.LogEntry?
	for _, logged in report.log do
		if logged.id == id then
			return logged
		end
	end
	return nil
end

local function failed(report: Report): { string }
	local names = {}
	for name, ok in report.grade.checks do
		if not ok then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

-- Day 9 with these steps on a shop seed, and whether the recovery plan held.
local function planHolds(steps: { SeasonWarGame.Action }): boolean
	local actions: Actions = { [9] = steps }
	return SeasonWarGame.run({ seed = SHOP_SEED, actions = actions }).grade.checks.recovery_plan_valid
end

local KILL: SeasonWarGame.Action = act({ kind = "kill", feature = "shop" })
local ROLLBACK: SeasonWarGame.Action = act({ kind = "rollback" })
local SCOPE: SeasonWarGame.Action = act({ kind = "scope" })
local RESTART: SeasonWarGame.Action = act({ kind = "restart" })
local KICK: SeasonWarGame.Action = act({ kind = "kick" })
local REPAIR_KICK: SeasonWarGame.Action = act({ kind = "repair", via = "kick" })
local REOPEN: SeasonWarGame.Action = act({ kind = "reopen", feature = "shop" })

describe("SeasonWarGame.run", function()
	it("runs 14 days and the 7-day tail", function()
		local report = SeasonWarGame.run({ seed = 1, actions = {} })
		expect(#report.days).toBe(21)
		expect(report.days[21].day).toBe(21)
		expect(#report.log).toBeGreaterThan(0)
	end)

	it("gives the same report for the same seed and actions", function()
		local first = SeasonWarGame.run({ seed = 42, actions = PASS })
		local second = SeasonWarGame.run({ seed = 42, actions = PASS })
		expect(second.log).toEqual(first.log)
		expect(second.grade).toEqual(first.grade)
		expect(SeasonWarGame.formatDay(second.days[9])).toBe(SeasonWarGame.formatDay(first.days[9]))
	end)

	it("changes the numbers with the seed, not the days of the events", function()
		local first = SeasonWarGame.run({ seed = 1, actions = {} })
		local second = SeasonWarGame.run({ seed = 2, actions = {} })
		expect(SeasonWarGame.formatDay(second.days[3])).never.toBe(SeasonWarGame.formatDay(first.days[3]))
		for _, id in { "d02-ftue-spike", "d05-rush-starts", "d09-bad-price", "d11-ads-test" } do
			expect(entry(first, id)).never.toBeNil()
			expect(entry(second, id)).never.toBeNil()
		end
	end)

	it("does not let your actions change the dice", function()
		local quiet = SeasonWarGame.run({ seed = 7, actions = {} })
		local busy = SeasonWarGame.run({ seed = 7, actions = PASS })
		local quietPrice = entry(quiet, "d09-bad-price")
		local busyPrice = entry(busy, "d09-bad-price")
		expect(quietPrice).never.toBeNil()
		expect(busyPrice).never.toBeNil()
		if quietPrice and busyPrice then
			expect(busyPrice.hour).toBe(quietPrice.hour)
		end
		expect(busy.days[1].newPlayers).toBe(quiet.days[1].newPlayers)
	end)
end)

describe("SeasonWarGame events", function()
	local report = SeasonWarGame.run({ seed = SeasonWarGame.DEFAULT_SEED, actions = {} })

	it("shows a lucky spike on day 2 while ExperimentRules says hold", function()
		local logged = entry(report, "d02-ftue-spike")
		expect(logged and logged.day).toBe(2)
		local view = report.days[2].experiment
		expect(view.verdict).toBe("hold")
		expect(view.goal.low).toBeGreaterThan(0)
		expect(view.nA).toBeLessThan(SeasonWarGame.MIN_N)
	end)

	it("starts the rush on day 5 and warns about the economy", function()
		local logged = entry(report, "d05-rush-starts")
		expect(logged and logged.day).toBe(5)
		expect(report.days[5].multiplier).toBe(3)
		expect(entry(report, "d05-alert-economy")).never.toBeNil()
	end)

	it("ships a bad price on day 9 and pages a SEV-1", function()
		local bad = entry(report, "d09-bad-price")
		local page = entry(report, "d09-alert-sev1")
		expect(bad and bad.day).toBe(9)
		expect(page and page.day).toBe(9)
		expect(page and string.sub(page.text, 1, 5)).toBe("SEV-1")
		if bad and page then
			expect(page.hour).toBe(bad.hour + 1)
		end
	end)

	it("starts a test ad campaign on day 11", function()
		expect(entry(report, "d11-ads-test")).never.toBeNil()
		local ads = report.days[11].ads
		expect(ads).never.toBeNil()
		expect(report.days[10].ads).toBeNil()
	end)
end)

describe("SeasonWarGame scenarios", function()
	it("vary with the seed across items, arms and ad outcomes", function()
		local items, arms, profits = {}, {}, {}
		for seed = 1, 16 do
			local scenario = SeasonWarGame.scenarioFor(seed)
			items[scenario.item] = true
			arms[scenario.arm] = true
			profits[tostring(scenario.profitable)] = true
		end
		expect(items.Shield).toBe(true)
		expect(items.Speed).toBe(true)
		expect(items.Repair).toBe(true)
		expect(arms.wins).toBe(true)
		expect(arms.flat).toBe(true)
		expect(arms.hurts).toBe(true)
		expect(profits["true"]).toBe(true)
		expect(profits["false"]).toBe(true)
	end)

	it("names the bad item on day 9", function()
		for _, seed in { SHOP_SEED, NO_PAYBACK_SEED, REPAIR_SEED } do
			local scenario = SeasonWarGame.scenarioFor(seed)
			local report = SeasonWarGame.run({ seed = seed, actions = {} })
			local logged = entry(report, "d09-bad-price")
			expect(logged and string.find(logged.text, scenario.item, 1, true)).never.toBeNil()
		end
		expect(SeasonWarGame.scenarioFor(REPAIR_SEED).item).toBe("Repair")
		expect(SeasonWarGame.scenarioFor(NO_PAYBACK_SEED).item).toBe("Speed")
		expect(SeasonWarGame.scenarioFor(SHOP_SEED).item).toBe("Shield")
	end)

	it("the shop switch contains every bad item and no other switch does", function()
		local shop: Actions = { [9] = { { kind = "kill", feature = "shop" } } }
		for _, seed in { SHOP_SEED, NO_PAYBACK_SEED, REPAIR_SEED } do
			expect(SeasonWarGame.scenarioFor(seed).feature).toBe("shop")
			expect(SeasonWarGame.run({ seed = seed, actions = shop }).grade.checks.sev1_contained).toBe(true)
			for _, other in { "upgrades", "quests", "offers", "coop" } do
				local wrong: Actions = { [9] = { { kind = "kill", feature = other } } }
				expect(SeasonWarGame.run({ seed = seed, actions = wrong }).grade.checks.sev1_contained).toBe(false)
			end
		end
	end)

	it("makes the same fixed answer fail on another seed", function()
		expect(SeasonWarGame.run({ seed = SeasonWarGame.DEFAULT_SEED, actions = PASS }).grade.passed).toBe(true)
		local wrongSeeds = 0
		for seed = 1, 12 do
			if not SeasonWarGame.run({ seed = seed, actions = PASS }).grade.passed then
				wrongSeeds += 1
			end
		end
		expect(wrongSeeds).toBeGreaterThan(0)
		expect(SeasonWarGame.run({ seed = REPAIR_SEED, actions = PASS }).grade.passed).toBe(false)
	end)

	it("lets a strategy that reads the dashboards win on any seed", function()
		for _, seed in REFERENCE_SEEDS do
			local report = SeasonWarGame.play(seed, reference)
			expect(failed(report)).toEqual({})
			expect(report.grade.passed).toBe(true)
		end
	end)
end)

describe("SeasonWarGame grading", function()
	it("passes the finished default-seed answer", function()
		local report = SeasonWarGame.run({ seed = SeasonWarGame.DEFAULT_SEED, actions = PASS })
		expect(failed(report)).toEqual({})
	end)

	it("fails the wrong strategy with the checks it breaks", function()
		for _, seed in { SeasonWarGame.DEFAULT_SEED, 1, 5, 6, 12345 } do
			local report = SeasonWarGame.run({ seed = seed, actions = FAIL })
			expect(report.grade.passed).toBe(false)
			for _, name in
				{
					"sev1_contained",
					"recovery_plan_valid",
					"no_early_experiment_call",
					"experiment_call_correct",
					"postmortem_from_log",
					"coins_in_bands_day14",
				}
			do
				expect(report.grade.checks[name]).toBe(false)
			end
			expect(#report.grade.reasons).toBeGreaterThan(5)
		end
	end)

	it("fails a program that does nothing, without crashing", function()
		local report = SeasonWarGame.run({ seed = 1, actions = {} })
		expect(report.grade.passed).toBe(false)
		expect(report.grade.checks.sev1_contained).toBe(false)
		expect(report.grade.checks.no_early_experiment_call).toBe(true)
		expect(report.grade.checks.experiment_call_correct).toBe(false)
	end)

	it("needs the kill switch off within 2 hours of the page", function()
		local late: Actions = { [10] = { { kind = "kill", feature = "shop" } } }
		local early: Actions = { [9] = { { kind = "kill", feature = "shop" } } }
		expect(SeasonWarGame.run({ seed = SHOP_SEED, actions = late }).grade.checks.sev1_contained).toBe(false)
		expect(SeasonWarGame.run({ seed = SHOP_SEED, actions = early }).grade.checks.sev1_contained).toBe(true)
	end)

	it("accepts the runbook order: kill, fix, scope, restart, kick, repair, reopen", function()
		expect(planHolds({
			KILL,
			ROLLBACK,
			SCOPE,
			RESTART,
			KICK,
			REPAIR_KICK,
			REOPEN,
			{ kind = "postmortem", timeline = {} },
		})).toBe(true)
	end)

	it("accepts a patch repair without a kick", function()
		local patch: SeasonWarGame.Action = act({ kind = "repair", via = "patch" })
		expect(planHolds({ KILL, ROLLBACK, SCOPE, RESTART, patch, REOPEN, { kind = "postmortem", timeline = {} } })).toBe(
			true
		)
	end)

	it("rejects a repair before the scope", function()
		local steps =
			{ KILL, ROLLBACK, RESTART, KICK, REPAIR_KICK, SCOPE, REOPEN, { kind = "postmortem", timeline = {} } }
		expect(planHolds(steps)).toBe(false)
	end)

	it("rejects a repair through the kick before the kick", function()
		local steps =
			{ KILL, ROLLBACK, SCOPE, RESTART, REPAIR_KICK, KICK, REOPEN, { kind = "postmortem", timeline = {} } }
		expect(planHolds(steps)).toBe(false)
	end)

	it("rejects a kick before the scope", function()
		local steps =
			{ KILL, ROLLBACK, KICK, SCOPE, RESTART, REPAIR_KICK, REOPEN, { kind = "postmortem", timeline = {} } }
		expect(planHolds(steps)).toBe(false)
	end)

	it("rejects a repair before the restart and a feature left off", function()
		local early =
			{ KILL, ROLLBACK, SCOPE, KICK, REPAIR_KICK, RESTART, REOPEN, { kind = "postmortem", timeline = {} } }
		local leftOff = { KILL, ROLLBACK, SCOPE, RESTART, KICK, REPAIR_KICK, { kind = "postmortem", timeline = {} } }
		expect(planHolds(early)).toBe(false)
		expect(planHolds(leftOff)).toBe(false)
	end)

	it("leaves the coins with the players when the repair came too soon", function()
		local early: Actions = { [9] = { KILL, ROLLBACK, REPAIR_KICK, SCOPE, RESTART, KICK, REOPEN } }
		local right: Actions = { [9] = { KILL, ROLLBACK, SCOPE, RESTART, KICK, REPAIR_KICK, REOPEN } }
		local soon = SeasonWarGame.run({ seed = SHOP_SEED, actions = early })
		local good = SeasonWarGame.run({ seed = SHOP_SEED, actions = right })
		local repaired = entry(good, "d09-repair")
		local tooSoon = entry(soon, "d09-repair")
		expect(repaired and string.find(repaired.text, "took back", 1, true)).never.toBeNil()
		expect(tooSoon and string.find(tooSoon.text, "nobody was repaired", 1, true)).never.toBeNil()
	end)

	it("calls an early experiment decision, but not an extend", function()
		local early: Actions = { [3] = { { kind = "experiment", decision = "keep" } } }
		local extend: Actions = { [3] = { { kind = "experiment", decision = "extend" } } }
		expect(SeasonWarGame.run({ seed = 1, actions = early }).grade.checks.no_early_experiment_call).toBe(false)
		expect(SeasonWarGame.run({ seed = 1, actions = extend }).grade.checks.no_early_experiment_call).toBe(true)
	end)

	it("wants the final call to be what ExperimentRules says that day", function()
		local quiet = SeasonWarGame.run({ seed = 1, actions = {} })
		local verdict = quiet.days[14].experiment.verdict
		expect(verdict == "ship" or verdict == "revert" or verdict == "keep").toBe(true)
		local other = if verdict == "keep" then "ship" else "keep"
		local right: Actions = { [14] = { { kind = "experiment", decision = verdict } } }
		local wrong: Actions = { [14] = { { kind = "experiment", decision = other } } }
		expect(SeasonWarGame.run({ seed = 1, actions = right }).grade.checks.experiment_call_correct).toBe(true)
		expect(SeasonWarGame.run({ seed = 1, actions = wrong }).grade.checks.experiment_call_correct).toBe(false)
		expect(quiet.grade.checks.experiment_call_correct).toBe(false)
	end)

	it("takes the ads decision from lifetime value after the creator share", function()
		local scale: Actions = { [11] = { { kind = "ads", budget = 500 } } }
		local stop: Actions = { [11] = { { kind = "ads", budget = 0 } } }
		expect(SeasonWarGame.scenarioFor(SHOP_SEED).profitable).toBe(true)
		expect(SeasonWarGame.scenarioFor(NO_PAYBACK_SEED).profitable).toBe(false)
		expect(SeasonWarGame.run({ seed = SHOP_SEED, actions = scale }).grade.checks.ads_judged_on_ltv).toBe(true)
		expect(SeasonWarGame.run({ seed = SHOP_SEED, actions = stop }).grade.checks.ads_judged_on_ltv).toBe(false)
		expect(SeasonWarGame.run({ seed = NO_PAYBACK_SEED, actions = scale }).grade.checks.ads_judged_on_ltv).toBe(
			false
		)
		expect(SeasonWarGame.run({ seed = NO_PAYBACK_SEED, actions = stop }).grade.checks.ads_judged_on_ltv).toBe(true)
	end)

	it("wants a post-mortem built from real log ids in time order", function()
		local function withTimeline(timeline: { string }): boolean
			local actions: Actions = {
				[9] = { { kind = "kill", feature = "shop" }, { kind = "postmortem", timeline = timeline } },
			}
			return SeasonWarGame.run({ seed = SHOP_SEED, actions = actions }).grade.checks.postmortem_from_log
		end
		local good = { "d05-alert-economy", "d09-bad-price", "d09-alert-sev1", "d09-kill-shop", "d09-contained" }
		expect(withTimeline(good)).toBe(true)
		expect(withTimeline({ "d09-bad-price", "d09-alert-sev1", "d09-kill-shop" })).toBe(false)
		expect(withTimeline({ "d05-alert-economy", "d09-bad-price", "d09-alert-sev1", "d09-kill-shop", "made-up" })).toBe(
			false
		)
		expect(withTimeline({ "d09-kill-shop", "d09-contained", "d05-alert-economy", "d09-bad-price" })).toBe(false)
	end)
end)

describe("SeasonWarGame actions", function()
	it("reports an unknown action instead of crashing", function()
		local actions: Actions = { [3] = { { kind = "dance" }, { kind = "config", key = "no_such_key", value = 1 } } }
		local report = SeasonWarGame.run({ seed = 1, actions = actions })
		expect(#report.days).toBe(21)
		expect(entry(report, "d03-unknown-action")).never.toBeNil()
		expect(entry(report, "d03-config")).never.toBeNil()
		expect(report.grade.checks.input_valid).toBe(false)
	end)

	it("reports a repair with no route", function()
		local actions: Actions =
			{ [9] = { { kind = "repair", via = "magic" }, { kind = "restore", feature = "shop" } } }
		local report = SeasonWarGame.run({ seed = 1, actions = actions })
		expect(entry(report, "d09-repair")).never.toBeNil()
		expect(entry(report, "d09-unknown-action")).never.toBeNil()
		expect(report.grade.checks.input_valid).toBe(false)
	end)

	it("reports a malformed action and a day outside 1 to 14", function()
		local actions: { [number]: { unknown } } = {
			[3] = { "not a table", { kind = "kill", feature = "nothing" } },
			[20] = { { kind = "restart" } },
		}
		local report = SeasonWarGame.run({ seed = 1, actions = (actions :: unknown) :: Actions })
		expect(entry(report, "d03-bad-action")).never.toBeNil()
		expect(entry(report, "d03-kill")).never.toBeNil()
		expect(entry(report, "d01-action-day")).never.toBeNil()
		expect(report.grade.checks.input_valid).toBe(false)
	end)

	it("clamps a config through LiveFlags.read", function()
		local actions: Actions = {
			[2] = {
				{ kind = "config", key = "scrap_rush", value = true },
				{ kind = "config", key = "scrap_rush_multiplier", value = 99 },
			},
		}
		local report = SeasonWarGame.run({ seed = 1, actions = actions })
		expect(report.days[3].multiplier).toBe(5)
		local logged = entry(report, "d02-config-scrap_rush_multiplier")
		expect(logged and string.find(logged.text, "= 5", 1, true)).never.toBeNil()
	end)

	it("lets a kill switch end the season's beats", function()
		local actions: Actions = { [5] = { { kind = "kill", feature = "season_s01" } } }
		local report = SeasonWarGame.run({ seed = 1, actions = actions })
		expect(report.days[5].multiplier).toBe(3)
		expect(report.days[6].multiplier).toBe(1)
		expect(report.days[6].beat).toBe("-")
	end)

	it("keeps the experiment closed after a call", function()
		local actions: Actions = {
			[8] = { { kind = "experiment", decision = "ship" }, { kind = "experiment", decision = "revert" } },
		}
		local report = SeasonWarGame.run({ seed = 1, actions = actions })
		expect(entry(report, "d08-experiment-2")).never.toBeNil()
		expect(report.grade.checks.input_valid).toBe(false)
		expect(report.days[10].experiment.verdict).toBe("closed (ship)")
	end)
end)

describe("SeasonWarGame.formatDay", function()
	it("prints the day, the experiment, the coins and the log ids", function()
		local report = SeasonWarGame.run({ seed = 1, actions = {} })
		local text = SeasonWarGame.formatDay(report.days[9])
		expect(text).toContain("== Day 9 ==")
		expect(text).toContain("ExperimentRules:")
		expect(text).toContain("Grinder")
		expect(text).toContain("[d09-alert-sev1]")
	end)
end)

describe("SeasonWarGame.seedFrom", function()
	it("is stable and small", function()
		expect(SeasonWarGame.seedFrom("user:1234")).toBe(SeasonWarGame.seedFrom("user:1234"))
		expect(SeasonWarGame.seedFrom("a")).never.toBe(SeasonWarGame.seedFrom("b"))
		expect(SeasonWarGame.seedFrom("a long pass code to hash")).toBeLessThan(16777216)
	end)
end)

local function seasonRow(id: string, starts: string, ends: string, multiplier: number): { [string]: unknown }
	return {
		id = id,
		season = "s02",
		label = id,
		kind = "scrap_rush",
		starts = starts,
		ends = ends,
		multiplier = multiplier,
		enabled = true,
	}
end

describe("SeasonWarGame.fromSeasonRows", function()
	local function rows(): { { [string]: unknown } }
		return {
			seasonRow("open", "2027-03-01T18:00Z", "2027-03-05T00:00Z", 1),
			seasonRow("rush", "2027-03-05T00:00Z", "2027-03-11T12:00Z", 2),
			seasonRow("late", "2027-03-14T00:00Z", "2027-03-20T00:00Z", 3),
		}
	end

	it("turns dates into days, day 1 being the first beat's UTC day", function()
		local season, problems = SeasonWarGame.fromSeasonRows(rows())
		expect(problems).toEqual({})
		expect(season ~= nil).toBe(true)
		local beats = (season :: SeasonWarGame.SeasonInput).beats
		expect(#beats).toBe(3)
		expect(beats[1].startDay).toBe(1)
		expect(beats[1].endDay).toBe(4)
		expect(beats[2].startDay).toBe(5)
		expect(beats[2].endDay).toBe(11)
		-- starts on day 14 and is cut to the 14 days you act on
		expect(beats[3].startDay).toBe(14)
		expect(beats[3].endDay).toBe(14)
		expect(beats[3].multiplier).toBe(3)
	end)

	it("drops a beat that starts after day 14 and a disabled one", function()
		local list = rows()
		table.insert(list, seasonRow("never", "2027-03-21T00:00Z", "2027-03-22T00:00Z", 2))
		list[1].enabled = false
		list[2].starts = "2027-03-02T00:00Z"
		local season = SeasonWarGame.fromSeasonRows(list)
		local beats = (season :: SeasonWarGame.SeasonInput).beats
		expect(#beats).toBe(2)
		expect(beats[1].id).toBe("rush")
		expect(beats[1].startDay).toBe(1)
	end)

	it("takes the arm and the Shield price from the options, else the stock draft's", function()
		local stock = SeasonWarGame.defaultSeason()
		local plain = SeasonWarGame.fromSeasonRows(rows()) :: SeasonWarGame.SeasonInput
		expect(plain.ftueArm).toBe(stock.ftueArm)
		expect(plain.shieldPrice).toBe(stock.shieldPrice)
		local own = SeasonWarGame.fromSeasonRows(rows(), { ftueArm = "pad_then_beacon", shieldPrice = 55 })
		expect((own :: SeasonWarGame.SeasonInput).ftueArm).toBe("pad_then_beacon")
		expect((own :: SeasonWarGame.SeasonInput).shieldPrice).toBe(55)
	end)

	it("pays coins only for scrap_rush beats", function()
		local list = rows()
		list[2].kind = "repair_week"
		local season = SeasonWarGame.fromSeasonRows(list) :: SeasonWarGame.SeasonInput
		expect(season.beats[2].multiplier).toBe(1)
		expect(season.beats[3].multiplier).toBe(3)
	end)

	it("refuses a season SeasonPlan finds problems with, and plays one it accepts", function()
		local short = { seasonRow("a", "2027-03-01T00:00Z", "2027-03-10T00:00Z", 2) }
		local season, problems = SeasonWarGame.fromSeasonRows(short)
		expect(season).toBeNil()
		expect(problems).toEqual({ "season s02: its beats span 9 days, but a season needs at least 14" })
		local overlap = rows()
		overlap[1].ends = "2027-03-06T00:00Z"
		local _, overlapProblems = SeasonWarGame.fromSeasonRows(overlap)
		expect(overlapProblems).toEqual({ "season: open and rush overlap" })
		local good = SeasonWarGame.fromSeasonRows(rows()) :: SeasonWarGame.SeasonInput
		local report = SeasonWarGame.run({ seed = 1, season = good })
		expect(#report.days).toBe(SeasonWarGame.TOTAL_DAYS)
		expect(report.days[5].beat).toBe("rush")
	end)

	it("checks the experiment window and refuses several seasons", function()
		local experiments =
			{ { id = "x", flag = "ftue_beam_hint", starts = "2027-03-06T00:00Z", ends = "2027-03-20T00:00Z" } }
		local _, problems = SeasonWarGame.fromSeasonRows(rows(), { experiments = experiments })
		expect(problems).toContain("experiment x overlaps beat rush")
		local mixed = rows()
		mixed[1].season = "s01"
		local none, mixedProblems = SeasonWarGame.fromSeasonRows(mixed)
		expect(none).toBeNil()
		expect(#mixedProblems).toBeGreaterThan(0)
	end)

	it("refuses an empty season", function()
		local none, problems = SeasonWarGame.fromSeasonRows({})
		expect(none).toBeNil()
		expect(problems).toEqual({ "season has no enabled beats" })
	end)
end)

describe("SeasonWarGame.defaultEconomy", function()
	it("matches the economy in the data folder", function()
		local economy = SeasonWarGame.defaultEconomy()
		local config = EconomyModel.config(1)
		expect(economy.rates).toEqual(config.rates)
		expect(economy.repairPerDrill).toBe(config.repairPerDrill)
		expect(config.shieldPrice).toBe(SeasonWarGame.defaultSeason().shieldPrice)
		expect(Content.price("Speed")).toBe(SeasonWarGame.ITEM_PRICES.Speed)
		expect(Content.price("Repair")).toBe(SeasonWarGame.ITEM_PRICES.Repair)
		local rows = Content.files().economy
		expect(#economy.rows).toBe(#rows)
		for index, row in rows do
			local mine = economy.rows[index]
			expect(mine.id).toBe(row.id)
			expect(mine.drills).toBe(row.drills)
			expect(mine.padsPerDrill).toBe(row.padsPerDrill)
			expect(mine.crawlersPerDrill).toBe(row.crawlersPerDrill)
			expect(mine.shieldsPerDay).toBe(row.shieldsPerDay)
			expect(mine.maxBalance).toBe(row.maxBalance)
			expect(mine.minSinkRatio).toBe(row.minSinkRatio)
			expect(mine.maxUpkeepShare).toBe(row.maxUpkeepShare)
		end
	end)
end)

describe("SeasonWarGame on the learner's own season", function()
	-- Season 2: launch x1 for 7 days, then a x3 rush from day 8.
	local function lateRush(): SeasonWarGame.SeasonInput
		local season = SeasonWarGame.fromSeasonRows({
			seasonRow("open", "2027-03-01T00:00Z", "2027-03-08T00:00Z", 1),
			seasonRow("rush", "2027-03-08T00:00Z", "2027-03-15T00:00Z", 3),
		})
		return season :: SeasonWarGame.SeasonInput
	end

	local function noRush(): SeasonWarGame.SeasonInput
		local season = SeasonWarGame.fromSeasonRows({
			seasonRow("open", "2027-03-01T00:00Z", "2027-03-08T00:00Z", 1),
			seasonRow("steady", "2027-03-08T00:00Z", "2027-03-15T00:00Z", 1),
		})
		return season :: SeasonWarGame.SeasonInput
	end

	it("stops an s02 rush with the s02 switch and not with the s01 switch", function()
		local rush = SeasonWarGame.fromSeasonRows({
			seasonRow("open", "2027-03-01T00:00Z", "2027-03-05T00:00Z", 1),
			seasonRow("rush", "2027-03-05T00:00Z", "2027-03-15T00:00Z", 3),
		}) :: SeasonWarGame.SeasonInput
		expect(rush.id).toBe("s02")
		local function play(action: SeasonWarGame.Action): Report
			return SeasonWarGame.run({ seed = 1, season = rush, actions = { [3] = { action } } })
		end
		local none = SeasonWarGame.run({ seed = 1, season = rush, actions = {} })
		expect(none.days[6].multiplier).toBe(3)
		expect(play(act({ kind = "kill", feature = "season_s02" })).days[6].multiplier).toBe(1)
		expect(play(act({ kind = "config", key = "season_s02_enabled", value = false })).days[6].beat).toBe("-")
		expect(play(act({ kind = "config", key = "season_s01_enabled", value = false })).days[6].multiplier).toBe(3)
		expect(play(act({ kind = "kill", feature = "season_s01" })).days[6].beat).toBe("rush")
	end)

	it("stops the stock draft with the s01 switch and not with the s02 switch", function()
		local actions: Actions = { [3] = { { kind = "kill", feature = "season_s02" } } }
		expect(SeasonWarGame.run({ seed = 1, actions = actions }).days[6].multiplier).toBe(3)
		local stopped: Actions = { [3] = { { kind = "kill", feature = "season_s01" } } }
		expect(SeasonWarGame.run({ seed = 1, actions = stopped }).days[6].multiplier).toBe(1)
	end)

	it("starts the economy incident on the first rush day of the season", function()
		local report = SeasonWarGame.run({ seed = 1, season = lateRush(), actions = {} })
		local logged = entry(report, "d08-rush-starts")
		expect(logged and logged.text).toBe("coins pay x3 today (beat rush)")
		expect(entry(report, "d05-rush-starts")).toBeNil()
		expect(entry(report, "d01-no-rush")).toBeNil()
		expect(entry(report, "d08-alert-economy")).never.toBeNil()
		expect(entry(report, "d05-alert-economy")).toBeNil()
	end)

	it("keeps the stock draft rush on day 5", function()
		local report = SeasonWarGame.run({ seed = 1, actions = {} })
		expect(entry(report, "d05-rush-starts")).never.toBeNil()
		expect(entry(report, "d01-no-rush")).toBeNil()
	end)

	it("says so once when the season has no rush, and grades the coins as usual", function()
		local report = SeasonWarGame.run({ seed = 1, season = noRush(), actions = {} })
		local logged = entry(report, "d01-no-rush")
		expect(logged and logged.text).toBe("no rush beat in days 1 to 14: the economy incident does not run")
		for _, logEntry in report.log do
			expect(string.find(logEntry.id, "rush-starts", 1, true)).toBeNil()
		end
		-- No rush, no inflation: the coins stay in their bands until the bad price, and
		-- once the incident is handled they end in band too.
		for day = 1, 8 do
			for _, row in report.days[day].coins do
				expect(row.ok).toBe(true)
			end
		end
		local handled = SeasonWarGame.play(1, reference, noRush())
		expect(handled.grade.checks.coins_in_bands_day14).toBe(true)
		expect(handled.grade.checks.coins_in_bands_day21).toBe(true)
		expect(report.days[8].multiplier).toBe(1)
	end)

	it("lets the dashboards-reading strategy win with a late rush, an early rush and none", function()
		local early = SeasonWarGame.fromSeasonRows({
			seasonRow("rush", "2027-03-01T00:00Z", "2027-03-08T00:00Z", 3),
			seasonRow("steady", "2027-03-08T00:00Z", "2027-03-15T00:00Z", 1),
		}) :: SeasonWarGame.SeasonInput
		for _, season in { lateRush(), early, noRush() } do
			for _, seed in { SeasonWarGame.DEFAULT_SEED, 1, 77 } do
				local report = SeasonWarGame.play(seed, reference, season)
				expect(report.grade.reasons).toEqual({})
			end
		end
	end)
end)

describe("SeasonWarGame experiment flag", function()
	local function rows(): { { [string]: unknown } }
		return {
			seasonRow("open", "2027-03-01T00:00Z", "2027-03-08T00:00Z", 1),
			seasonRow("rush", "2027-03-08T00:00Z", "2027-03-15T00:00Z", 2),
		}
	end

	local function window(flag: string, starts: string, ends: string)
		return { id = "x", flag = flag, starts = starts, ends = ends }
	end

	it("reads the flag and the test arm from the overlapping experiment row", function()
		local arm, flag = SeasonWarGame.experimentArm(rows(), {
			window("ftue_hint_delay", "2027-01-01T00:00Z", "2027-01-15T00:00Z"),
			window("ftue_beam_hint", "2027-03-01T00:00Z", "2027-03-15T00:00Z"),
		})
		expect(arm).toBe("beacon_only")
		expect(flag).toBe("ftue_beam_hint")
		local none, noFlag =
			SeasonWarGame.experimentArm(rows(), { window("ftue_beam_hint", "2027-01-01T00:00Z", "2027-01-15T00:00Z") })
		expect(none).toBeNil()
		expect(noFlag).toBeNil()
	end)

	it("names a flag that is not a two-arm string and reports it as an input problem", function()
		local arm, flag =
			SeasonWarGame.experimentArm(rows(), { window("ftue_hint_delay", "2027-03-01T00:00Z", "2027-03-15T00:00Z") })
		expect(arm).toBeNil()
		expect(flag).toBe("ftue_hint_delay")
		local season =
			SeasonWarGame.fromSeasonRows(rows(), { ftueArm = arm, experimentFlag = flag }) :: SeasonWarGame.SeasonInput
		local report = SeasonWarGame.run({ seed = 1, season = season, actions = {} })
		expect(report.grade.checks.input_valid).toBe(false)
		local logged = entry(report, "d01-plan")
		expect(logged and logged.text).toBe("the war-game can test a two-arm string flag; ftue_hint_delay is not one")
		local unknown =
			SeasonWarGame.fromSeasonRows(rows(), { experimentFlag = "no_such_flag" }) :: SeasonWarGame.SeasonInput
		local unknownReport = SeasonWarGame.run({ seed = 1, season = unknown, actions = {} })
		expect(unknownReport.grade.checks.input_valid).toBe(false)
	end)

	it("shows the flag in the dashboard experiment line", function()
		local report = SeasonWarGame.run({ seed = 1, actions = {} })
		expect(report.days[1].experiment.flag).toBe("ftue_beam_hint")
		expect(SeasonWarGame.formatDay(report.days[1])).toContain("FTUE (ftue_beam_hint) to ")
	end)
end)

describe("SeasonWarGame.resolveSeason", function()
	it("plays the stock draft for nothing and for its own id", function()
		local none, noneMessage = SeasonWarGame.resolveSeason(nil)
		expect(none).toBeNil()
		expect(noneMessage).toBeNil()
		local stock, stockMessage = SeasonWarGame.resolveSeason("s01")
		expect(stock).toBeNil()
		expect(stockMessage).toBeNil()
	end)

	it("turns another id into a message, not a crash", function()
		local season, message = SeasonWarGame.resolveSeason("s02")
		expect(season).toBeNil()
		expect(message).toContain("season s02 is not in the stock draft")
		local _, odd = SeasonWarGame.resolveSeason(42)
		expect(odd).toContain("season must be")
	end)

	it("plays valid rows and returns the SeasonPlan problems for invalid ones", function()
		local good, goodMessage = SeasonWarGame.resolveSeason({
			seasonRow("open", "2027-03-01T00:00Z", "2027-03-08T00:00Z", 1),
			seasonRow("rush", "2027-03-08T00:00Z", "2027-03-15T00:00Z", 2),
		})
		expect(goodMessage).toBeNil()
		expect(good and good.id).toBe("s02")
		local bad, badMessage =
			SeasonWarGame.resolveSeason({ seasonRow("a", "2027-03-01T00:00Z", "2027-03-10T00:00Z", 2) })
		expect(bad).toBeNil()
		expect(badMessage).toBe("season s02: its beats span 9 days, but a season needs at least 14")
	end)
end)
