--!strict

-- Starts from m17-live-season.
-- Level 3 check for the pro capstone's part 2: run your Season 2 through the
-- 14-day live-season war-game (src/shared/SeasonWarGame.luau) with the
-- actions in work/season_actions.luau, and report each named check the game
-- grades. Your Season 2 is the rows of season.json whose season id is s02,
-- the FTUE experiment in experiments.json that overlaps them, and the
-- Shield price in items.json. SeasonPlan checks them first: a season it
-- refuses fails here and the game does not run. With no s02 rows the game
-- plays its stock draft, and says so. The seed comes from the Studio player's UserId, so what is right
-- (which coin item ships the bad price, whether the FTUE arm wins, whether
-- the ads pay back) differs from learner to learner. With no player (a
-- plain check) it is the challenge's own seed. The test prints the seed:
-- lune run scripts/lune/season-wargame --seed <it> reads the dashboards
-- outside Studio. The learner file returns either a table of actions per
-- day or a function that reads the dashboards (SeasonWarGame.play).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

type SeasonRow = {
	id: string,
	season: string?,
	starts: string,
	ends: string,
	enabled: boolean,
}
type ExperimentRow = { id: string, flag: string, starts: string, ends: string }
type Action = { [string]: unknown }
type Actions = { [number]: { Action } }
type Strategy = (report: Report, day: number) -> { Action }

type Report = {
	grade: {
		checks: { [string]: boolean },
		passed: boolean,
		reasons: { string },
	},
}

local Shared = ReplicatedStorage:WaitForChild("Shared")

type SeasonInput = { beats: { unknown }, ftueArm: string, shieldPrice: number }
type SeasonOptions = {
	ftueArm: string?,
	experimentFlag: string?,
	shieldPrice: number?,
	experiments: { ExperimentRow }?,
}

local SeasonWarGame = require(Shared:WaitForChild("SeasonWarGame")) :: {
	DEFAULT_SEED: number,
	experimentArm: (rows: { SeasonRow }, experiments: { ExperimentRow }) -> (string?, string?),
	seedFrom: (text: string) -> number,
	run: (input: { seed: number, actions: Actions, season: SeasonInput? }) -> Report,
	play: (seed: number, strategy: Strategy, season: SeasonInput?) -> (Report, Actions),
	fromSeasonRows: (rows: { SeasonRow }, opts: SeasonOptions?) -> (SeasonInput?, { string }),
}
local SeasonPlan = require(Shared:WaitForChild("SeasonPlan")) :: {
	beatsFor: (beats: { SeasonRow }, seasonId: string) -> { SeasonRow },
}
local Content = require(Shared:WaitForChild("Content")) :: {
	files: () -> { season: { SeasonRow }, experiments: { ExperimentRow } },
	price: (id: string) -> number,
}

local answer = require(script.Parent:WaitForChild("work"):WaitForChild("season_actions")) :: Actions | Strategy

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

-- Season 2 as the learner planned it, or nil for the stock draft. A season
-- SeasonPlan refuses comes back as a message instead.
local function learnersSeason(): (SeasonInput?, string?)
	local files = Content.files()
	local rows = SeasonPlan.beatsFor(files.season, "s02")
	if #rows == 0 then
		print("WARGAME season: stock draft (no s02 rows in season.json)")
		return nil, nil
	end
	-- The experiment whose window overlaps Season 2 puts its flag and the arm
	-- under test in play (a flag that is not a two-arm string fails input_valid);
	-- with none, the stock draft's arm stays.
	local arm, experimentFlag = SeasonWarGame.experimentArm(rows, files.experiments)
	local season, problems = SeasonWarGame.fromSeasonRows(rows, {
		ftueArm = arm,
		experimentFlag = experimentFlag,
		shieldPrice = Content.price("Shield"),
		experiments = files.experiments,
	})
	if season == nil then
		return nil, "WARGAME season s02 is not valid: " .. table.concat(problems, "; ")
	end
	print(string.format("WARGAME season: s02 (%d beats, days 1 to 14)", #season.beats))
	return season, nil
end

local function run(ctx: ChallengeCtx?)
	local season, invalid = learnersSeason()
	if invalid ~= nil then
		print(invalid)
		expect(ctx, "season_valid", false, invalid)
		print("TEST SUITE DONE")
		return
	end
	local seed = SeasonWarGame.DEFAULT_SEED
	local player = Players:GetPlayers()[1]
	if player ~= nil and typeof(player.UserId) == "number" then
		seed = SeasonWarGame.seedFrom("user:" .. tostring(player.UserId))
	end
	print(string.format("WARGAME seed %d (lune run scripts/lune/season-wargame --seed %d)", seed, seed))
	local report: Report
	if typeof(answer) == "function" then
		report = (SeasonWarGame.play(seed, answer, season))
	else
		report = SeasonWarGame.run({ seed = seed, actions = answer, season = season })
	end

	local names = {}
	for name in report.grade.checks do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local why = "no reason given"
		for _, reason in report.grade.reasons do
			if string.sub(reason, 1, #name + 2) == name .. ": " then
				why = string.sub(reason, #name + 3)
			end
		end
		expect(ctx, name, report.grade.checks[name] == true, why)
	end
	expect(ctx, "season_passed", report.grade.passed, "every check above must pass in the same run")

	print("TEST SUITE DONE")
end

return {
	name = "pro-capstone-wargame",
	milestone = "m17-live-season",
	run = run,
}
