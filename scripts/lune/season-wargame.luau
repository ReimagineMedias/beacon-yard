--!nocheck
-- Plays your actions through the 14-day live-season war-game (m17, pro
-- capstone part 2) and prints each day's dashboard, then the grade.
-- Your actions are a Luau file that returns { [day] = { action, ... } };
-- the default is challenges/work/season_actions.luau, the file the
-- pro-capstone-wargame challenge reads. Two finished examples sit in
-- scripts/lune/wargame-samples: pass.luau and fail.luau.
--
-- The seed decides what is right (which coin item ships the bad price,
-- whether the FTUE arm wins, whether the ads pay back) but never the days or
-- shapes of the four events. By default it is the challenge's own seed. In
-- Studio the challenge seeds from your UserId and prints the number: use
-- --seed N, or --user ID to derive the same seed from a UserId.
-- The file returns a table of actions per day, or a function(report, day)
-- that reads the dashboards and returns that day's actions.
--
-- --season <path> plays your own season instead of the stock draft: a JSON
-- file of season.json-shaped rows (see wargame-samples/season2.json). With
-- several seasons in it, --season-id ID picks one; the default is the
-- newest id. SeasonPlan checks the rows first (with the game's
-- experiments.json), and a season it refuses is not played. The FTUE arm
-- and the Shield price come from the game's data, as in the challenge.
--
-- Usage (from the repo root):
--   lune run scripts/lune/season-wargame [actions-file] [--seed N | --user ID]
--     [--day N] [--season <path> [--season-id ID]]
-- --day N stops after day N and prints no grade. Exit code 1 when a check
-- fails or the season is refused.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local serde = require("@lune/serde")

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local SeasonWarGame = DataModel.shared("SeasonWarGame")
local SeasonPlan = DataModel.shared("SeasonPlan")
local Content = DataModel.shared("Content")

local args = process.args
local file = "challenges/work/season_actions.luau"
local seed = nil
local user = nil
local lastDay = SeasonWarGame.TOTAL_DAYS
local seasonPath = nil
local seasonId = nil
local index = 1
while index <= #args do
	local arg = args[index]
	if arg == "--seed" then
		seed = tonumber(args[index + 1])
		index += 2
	elseif arg == "--user" then
		user = args[index + 1]
		index += 2
	elseif arg == "--season" then
		seasonPath = args[index + 1]
		index += 2
	elseif arg == "--season-id" then
		seasonId = args[index + 1]
		index += 2
	elseif arg == "--day" then
		lastDay = math.min(tonumber(args[index + 1]) or lastDay, SeasonWarGame.TOTAL_DAYS)
		index += 2
	else
		file = arg
		index += 1
	end
end

local answer = luau.load(fs.readFile(file), { debugName = file })()
if type(answer) ~= "table" and type(answer) ~= "function" then
	print(file .. " must return a table of { [day] = { actions } } or a function(report, day)")
	process.exit(1)
end
if seed == nil then
	seed = if user then SeasonWarGame.seedFrom("user:" .. user) else SeasonWarGame.DEFAULT_SEED
end

-- The season to play: the stock draft (nil) or the rows of one season.
local season = nil
if seasonPath ~= nil then
	local rows = serde.decode("json", fs.readFile(seasonPath))
	if type(rows) ~= "table" then
		print(seasonPath .. " must hold a JSON list of season.json-shaped rows")
		process.exit(1)
	end
	local ids = SeasonPlan.seasonIds(rows)
	local id = seasonId or ids[#ids]
	local mine = SeasonPlan.beatsFor(rows, id or "")
	if #mine == 0 then
		print(
			string.format(
				"WARGAME season %s is not valid: no rows (the file has %s)",
				tostring(id),
				table.concat(ids, ", ")
			)
		)
		process.exit(1)
	end
	local files = Content.files()
	local problems
	local arm, experimentFlag = SeasonWarGame.experimentArm(mine, files.experiments)
	season, problems = SeasonWarGame.fromSeasonRows(mine, {
		ftueArm = arm,
		experimentFlag = experimentFlag,
		shieldPrice = Content.price("Shield"),
		experiments = files.experiments,
	})
	if season == nil then
		print(string.format("WARGAME season %s is not valid: %s", id, table.concat(problems, "; ")))
		process.exit(1)
	end
	print(string.format("WARGAME season: %s (%d beats, days 1 to 14)", id, #season.beats))
end

local report
if type(answer) == "function" then
	report = SeasonWarGame.play(seed, answer, season)
else
	report = SeasonWarGame.run({ seed = seed, actions = answer, season = season })
end
for day = 1, lastDay do
	print(SeasonWarGame.formatDay(report.days[day]))
end

if lastDay < SeasonWarGame.TOTAL_DAYS then
	return
end
print("")
print(
	string.format(
		"Grade (seed %d, season D7 %.1f%% against %.1f%% before)",
		seed,
		report.summary.seasonD7 * 100,
		report.summary.baselineD7 * 100
	)
)
local names = {}
for name in report.grade.checks do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	print(string.format("  %s %s", if report.grade.checks[name] then "ok  " else "FAIL", name))
end
for _, reason in report.grade.reasons do
	print("  - " .. reason)
end
if not report.grade.passed then
	process.exit(1)
end
