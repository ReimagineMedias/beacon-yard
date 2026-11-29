--!nocheck
-- Checks the live-season war-game end to end.
--   * reference.luau (a strategy that reads the dashboards) wins on every
--     seed, and so does the same code in the challenge's solution.
--   * pass.luau, a fixed answer, passes the default seed, but not every
--     other seed: what is right depends on the numbers.
--   * fail.luau fails the checks its mistakes break.
--   * The stock learner file fails without crashing.
--   * The challenge test, as Studio runs it, passes with the reference and
--     fails with the stock file.
--   * Your own season: the challenge plays the s02 rows of season.json and
--     refuses a season SeasonPlan finds problems with; the command line does
--     the same with --season (a valid file plays, an invalid one is refused,
--     no flag plays the stock draft).
--
-- Usage (from the repo root): lune run scripts/lune/check-wargame

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local SeasonWarGame = DataModel.shared("SeasonWarGame")

local SEEDS = { SeasonWarGame.DEFAULT_SEED, 1, 2, 5, 6, 7, 12, 13, 77, 12345, 999999 }
local failures = 0

local function report(ok: boolean, name: string, detail: string?)
	if not ok then
		failures += 1
	end
	print(
		string.format(
			"%s %s%s",
			if ok then "ok  " else "FAIL",
			name,
			if not ok and detail ~= nil and detail ~= "" then ": " .. detail else ""
		)
	)
end

local function load(source: string, name: string)
	return luau.load(source, { debugName = name })()
end

local function failedChecks(result): string
	local names = {}
	for name, ok in result.grade.checks do
		if not ok then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return table.concat(names, ", ")
end

-- The reference strategy's code, and the same code in the solution guide.
local referenceSource = fs.readFile("scripts/lune/wargame-samples/reference.luau")
local solution = fs.readFile("challenges/solutions/pro-capstone-wargame.md")
local block = string.match(solution, "```lua\n(return function%(report, day%).-)\n```")
report(block ~= nil, "solution shows the reference strategy")
local body = string.sub(referenceSource, (string.find(referenceSource, "return function(report, day)", 1, true)))
report(block == string.gsub(body, "\n$", ""), "solution block matches reference.luau")

local strategies = {
	reference = load(referenceSource, "reference"),
	solution = if block
		then load(block, "solution")
		else function()
			return {}
		end,
}
local scenarios = {}
for name, strategy in strategies do
	for _, seed in SEEDS do
		local result = SeasonWarGame.play(seed, strategy)
		local scenario = SeasonWarGame.scenarioFor(seed)
		scenarios[string.format("%s/%s/%s", scenario.item, scenario.arm, tostring(scenario.profitable))] = true
		report(result.grade.passed, string.format("%s strategy, seed %d", name, seed), failedChecks(result))
	end
end
local kinds = 0
for _ in scenarios do
	kinds += 1
end
report(kinds >= 6, string.format("the seeds cover %d different scenarios", kinds))

-- The fixed answer is for the default seed only.
local pass = load(fs.readFile("scripts/lune/wargame-samples/pass.luau"), "pass")
local passed, failedSeeds = 0, 0
for _, seed in SEEDS do
	if SeasonWarGame.run({ seed = seed, actions = pass }).grade.passed then
		passed += 1
	else
		failedSeeds += 1
	end
end
local atDefault = SeasonWarGame.run({ seed = SeasonWarGame.DEFAULT_SEED, actions = pass })
report(atDefault.grade.passed, "pass sample, default seed", failedChecks(atDefault))
report(failedSeeds > 0, string.format("pass sample fails %d of %d seeds", failedSeeds, #SEEDS))

-- The fail sample fails the checks its mistakes break, on every seed.
local failing = load(fs.readFile("scripts/lune/wargame-samples/fail.luau"), "fail")
local EXPECTED = {
	"sev1_contained",
	"recovery_plan_valid",
	"no_early_experiment_call",
	"experiment_call_correct",
	"postmortem_from_log",
	"coins_in_bands_day14",
}
for _, seed in SEEDS do
	local result = SeasonWarGame.run({ seed = seed, actions = failing })
	local missed = {}
	for _, name in EXPECTED do
		if result.grade.checks[name] ~= false then
			table.insert(missed, name)
		end
	end
	report(
		not result.grade.passed and #missed == 0 and #result.grade.reasons >= #EXPECTED,
		string.format("fail sample, seed %d", seed),
		if #missed > 0 then "did not fail " .. table.concat(missed, ", ") else nil
	)
end

-- The stock learner file does nothing and must fail cleanly.
local stock = load(fs.readFile("challenges/work/season_actions.luau"), "stock")
local stockResult = SeasonWarGame.run({ seed = SeasonWarGame.DEFAULT_SEED, actions = stock })
report(not stockResult.grade.passed, "stock learner file fails", nil)

-- The challenge test, as Studio runs it, with an answer file in work.
local function runChallenge(
	answerPath: string,
	id: string,
	setup: ((files: { season: { { [string]: unknown } } }) -> ())?
): (number, { string })
	local work = DataModel.folder("challenges/.wargame-" .. id, "work", {
		season_actions = DataModel.module(answerPath, "season_actions"),
	})
	local folder = DataModel.folder("challenges/.wargame-root-" .. id, "challenges", { work = work })
	local challenge = DataModel.require(DataModel.module("challenges/pro-capstone-wargame.luau", id, folder))
	if setup ~= nil then
		setup(DataModel.shared("Content").files())
	end
	local okCount, failed = 0, {}
	challenge.run({
		expect = function(name, good, reason)
			if good then
				okCount += 1
			else
				table.insert(failed, name .. ": " .. tostring(reason))
			end
		end,
	})
	return okCount, failed
end

local okCount, failed = runChallenge("scripts/lune/wargame-samples/reference.luau", "reference", nil)
report(
	#failed == 0 and okCount > 0,
	string.format("challenge with the reference strategy, %d checks", okCount),
	failed[1]
)
DataModel.reset()
local _, stockFailed = runChallenge("challenges/work/season_actions.luau", "stock", nil)
report(#stockFailed > 0, "challenge with the stock file fails", nil)

-- The economy incident follows the learner's rush: the reference strategy
-- wins on the sample season (rush on day 5), on a copy whose rush starts on
-- day 8, and on a copy with no rush at all, on every seed.
local function sampleCopy(change: (rows: { { [string]: unknown } }) -> ())
	local rows = serde.decode("json", fs.readFile("scripts/lune/wargame-samples/season2.json"))
	change(rows)
	return rows
end
local ownSeasons = {
	{ name = "season2.json", rows = sampleCopy(function() end), rush = "d05-rush-starts" },
	{
		name = "rush from day 8",
		rows = sampleCopy(function(rows)
			rows[1].ends, rows[2].starts, rows[2].ends = "2027-03-08T00:00Z", "2027-03-08T00:00Z", "2027-03-13T00:00Z"
		end),
		rush = "d08-rush-starts",
	},
	{
		name = "no rush",
		rows = sampleCopy(function(rows)
			rows[2].multiplier = 1
		end),
		rush = "d01-no-rush",
	},
}
for _, own in ownSeasons do
	local season, problems = SeasonWarGame.fromSeasonRows(own.rows)
	report(season ~= nil, own.name .. " is a valid season", table.concat(problems, "; "))
	if season ~= nil then
		local lost = {}
		for _, seed in SEEDS do
			local result = SeasonWarGame.play(seed, strategies.reference, season)
			if not result.grade.passed then
				table.insert(lost, string.format("%d (%s)", seed, failedChecks(result)))
			end
		end
		report(#lost == 0, "reference strategy wins " .. own.name .. " on every seed", table.concat(lost, "; "))
		local first = SeasonWarGame.run({ seed = SeasonWarGame.DEFAULT_SEED, season = season, actions = {} })
		local found = false
		for _, entry in first.log do
			found = found or entry.id == own.rush
		end
		report(found, own.name .. " logs " .. own.rush, nil)
	end
end

-- The challenge plays the learner's Season 2: the s02 rows of season.json.
local sampleRows = serde.decode("json", fs.readFile("scripts/lune/wargame-samples/season2.json"))
local function withRows(rows)
	return function(files)
		for _, row in rows do
			table.insert(files.season, row)
		end
	end
end
DataModel.reset()
local ownCount, ownFailed = runChallenge("scripts/lune/wargame-samples/reference.luau", "own", withRows(sampleRows))
report(#ownFailed == 0 and ownCount > 0, "challenge plays a valid s02 season", ownFailed[1])
DataModel.reset()
local shortRows = serde.decode("json", fs.readFile("scripts/lune/wargame-samples/season2.json"))
shortRows[3] = nil
local _, shortFailed = runChallenge("scripts/lune/wargame-samples/reference.luau", "short", withRows(shortRows))
report(
	#shortFailed == 1 and string.find(shortFailed[1], "season s02: its beats span 10 days", 1, true) ~= nil,
	"challenge refuses a too short s02 season",
	shortFailed[1]
)
DataModel.reset()

-- The command line: --season plays a file, refuses a bad one, and without
-- the flag plays the stock draft.
local function cli(...: string): (boolean, string)
	local result = process.exec("lune", { "run", "scripts/lune/season-wargame", ... })
	return result.ok, result.stdout .. result.stderr
end
local reference = "scripts/lune/wargame-samples/reference.luau"
local okOwn, ownOut = cli(reference, "--season", "scripts/lune/wargame-samples/season2.json", "--day", "2")
report(
	okOwn and string.find(ownOut, "WARGAME season: s02 (3 beats, days 1 to 14)", 1, true) ~= nil,
	"--season plays a valid s02 file",
	ownOut
)
local okPick, pickOut =
	cli(reference, "--season", "scripts/lune/wargame-samples/season2.json", "--season-id", "s02", "--day", "1")
report(okPick and string.find(pickOut, "WARGAME season: s02", 1, true) ~= nil, "--season-id picks a season", pickOut)
local okNone, noneOut = cli(reference, "--season", "scripts/lune/wargame-samples/season2.json", "--season-id", "s09")
report(
	not okNone and string.find(noneOut, "WARGAME season s09 is not valid", 1, true) ~= nil,
	"--season-id with no rows is refused",
	noneOut
)
if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/season-short.json", serde.encode("json", shortRows))
local okShort, shortOut = cli(reference, "--season", "build/season-short.json")
report(
	not okShort
		and string.find(shortOut, "WARGAME season s02 is not valid: season s02: its beats span 10 days", 1, true) ~= nil
		and string.find(shortOut, "== Day", 1, true) == nil,
	"--season refuses an invalid file and plays nothing",
	shortOut
)
local okStock, stockOut = cli(reference, "--day", "1")
report(
	okStock
		and string.find(stockOut, "WARGAME season", 1, true) == nil
		and string.find(stockOut, "beat launch", 1, true) ~= nil,
	"no --season plays the stock draft",
	stockOut
)

if failures > 0 then
	process.exit(1)
end
