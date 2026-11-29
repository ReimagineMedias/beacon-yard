--!strict

-- The 14-day live-season war-game (m17, pro capstone part 2).
-- You run Season 2 of Beacon Yard for 14 simulated days, then watch a
-- 7-day tail with no actions (days 15 to 21). Each day prints a dashboard.
-- You answer with a list of actions per day. Four things go wrong on a
-- script: a lucky FTUE spike on day 2, inflation from the rush beat on
-- day 5, a bad coin price on day 9 (SEV-1), and an ad campaign on day 11.
-- The days and shapes are fixed. What is right depends on the seed: which
-- coin item ships with the bad price (Shield, Speed or Repair, and so which
-- kill switch and which players), whether the FTUE arm really wins, does
-- nothing or hurts the Day 1 guardrail, and whether the ad campaign pays
-- back after the creator share. Read the dashboards, not a friend's file.
--
-- It is plain Luau with no Roblox services, no clock and no math.random,
-- so it runs in Lune, in the specs and in the course's browser runner.
-- The same input always gives the same report. The seed only changes the
-- numbers (how lucky the spike is, which hour the bad price ships), never
-- the shape of the four events. The challenge seeds from the Studio
-- player's UserId (seedFrom), so a file copied from another learner usually
-- fails. That stops casual copying, not a determined learner: a strategy
-- that reads the dashboards (see play) wins on any seed.
--
-- It is built from the modules the game ships: EconomySim (daily coins and
-- the balance bands), LiveOpsCalendar (beats and the multiplier clamp),
-- LiveFlags (clamping a config change), FtueMachine (the goal step),
-- LaunchMetrics (hourly health and alerts), IncidentOps (triage and the
-- recovery plan: kill switch, fix, scope, restart, kick, repair, post-
-- mortem) and ExperimentRules (the call on the experiment). SeasonPlan
-- checks a season you plan in season.json rows (fromSeasonRows).
--
-- Time: an action listed under day N is taken when you read day N. A SEV-1
-- pages you at once, so on that day your actions land one hour after the
-- page. On a quiet day you read in the evening, so they land at the end of
-- the day and change what happens from day N + 1.

local EconomySim = require(script.Parent.EconomySim)
local ExperimentRules = require(script.Parent.ExperimentRules)
local Ftue = require(script.Parent.FtueMachine)
local IncidentOps = require(script.Parent.IncidentOps)
local LaunchMetrics = require(script.Parent.LaunchMetrics)
local LiveFlags = require(script.Parent.LiveFlags)
local LiveOpsCalendar = require(script.Parent.LiveOpsCalendar)
local SeasonPlan = require(script.Parent.SeasonPlan)

export type SeasonBeat = {
	id: string,
	label: string,
	startDay: number,
	endDay: number,
	multiplier: number,
}

-- Season 2 as the learner plans it.
export type SeasonInput = {
	beats: { SeasonBeat },
	-- The season's id ("s01" when missing). Its switch, season_<id>_enabled,
	-- is the one that stops the beats and the cohort's season lift.
	id: string?,
	-- The experiment's flag ("ftue_beam_hint" when missing): a LiveFlags
	-- string flag with two oneOf values, the default being the control.
	flag: string?,
	-- The arm under test: a value of that flag.
	ftueArm: string,
	-- What a Shield costs in coins.
	shieldPrice: number,
}

-- One thing you do: a table with a kind and the fields that kind needs.
export type Action = { [string]: unknown }

-- A player type from economy.json, with the share of players it stands for.
export type Row = {
	id: string,
	drills: number,
	padsPerDrill: number,
	crawlersPerDrill: number,
	shieldsPerDay: number,
	minBalance: number,
	maxBalance: number,
	minSinkRatio: number,
	maxUpkeepShare: number,
	share: number,
}

export type Economy = {
	rows: { Row },
	rates: EconomySim.Rates,
	repairPerDrill: number,
}

export type RunInput = {
	seed: number,
	season: SeasonInput?,
	economy: Economy?,
	actions: { [number]: { Action } }?,
}

export type LogEntry = {
	id: string,
	day: number,
	hour: number,
	kind: string,
	text: string,
}

export type CoinRow = {
	id: string,
	balance: number,
	ok: boolean,
	reason: string,
}

export type ExperimentView = {
	-- The flag under test, such as ftue_beam_hint.
	flag: string,
	nA: number,
	nB: number,
	rateA: number,
	rateB: number,
	goal: ExperimentRules.Interval,
	guard: ExperimentRules.Interval,
	-- What ExperimentRules says today, or "closed (ship)" once you called it.
	verdict: string,
}

export type AdsView = {
	budget: number,
	plays: number,
	costPerPlay: number,
	-- Robux the campaign's players spent, before the creator share.
	earnings: number,
}

export type DayDashboard = {
	day: number,
	beat: string,
	multiplier: number,
	newPlayers: number,
	returning: number,
	players: number,
	peakCcu: number,
	d1: number?,
	d7: number?,
	experiment: ExperimentView,
	coins: { CoinRow },
	coinsIn: number,
	coinsOut: number,
	servers: number,
	meanFps: number,
	worstFps: number,
	errorsPerServer: number,
	versions: number,
	alerts: { string },
	ads: AdsView?,
	entries: { LogEntry },
}

export type Grade = {
	checks: { [string]: boolean },
	passed: boolean,
	reasons: { string },
}

-- What the seed decides. The days and shapes of the events never change.
export type Scenario = {
	-- The coin item that ships with a negative price on day 9.
	item: string,
	-- The feature whose kill switch stops it.
	feature: string,
	-- "wins" (the arm helps), "flat" (it does nothing) or "hurts" (it looks
	-- good but cuts Day 1 retention).
	arm: string,
	-- True when the campaign earns back its cost after the creator share.
	profitable: boolean,
}

export type Summary = {
	seasonD7: number,
	baselineD7: number,
}

export type Report = {
	days: { DayDashboard },
	log: { LogEntry },
	grade: Grade,
	summary: Summary,
}

local SeasonWarGame = {}

SeasonWarGame.ACTION_DAYS = 14
SeasonWarGame.TOTAL_DAYS = 21
-- The D7 the game had before the season. The season's cohort must match it.
SeasonWarGame.BASELINE_D7 = 0.16
-- The experiment may not be called before this day, or below this many
-- players in each group.
SeasonWarGame.DECISION_DAY = 7
SeasonWarGame.MIN_N = 450
-- The daily Robux budget of the campaign that starts on day 11.
SeasonWarGame.TEST_BUDGET = 100
-- Roblox keeps 30% of Robux spent in the game, so the creator keeps 70%.
SeasonWarGame.CREATOR_SHARE = 0.7
-- A SEV-1 must be contained within this many hours of its page.
SeasonWarGame.CONTAIN_HOURS = 2
-- You read the page and act this many hours after it.
SeasonWarGame.RESPONSE_HOURS = 1

-- Thresholds for the war-game's fleet. Like the launch dashboard's, but
-- coins earned per coin spent is flagged above 1.8: a healthy yard earns
-- about what it spends, and a x3 rush earns about twice as much.
SeasonWarGame.THRESHOLDS = {
	minFps = 45,
	maxErrorsPerServerMinute = 5,
	maxMemoryMb = 3000,
	maxEarnSpendRatio = 1.8,
} :: LaunchMetrics.Thresholds

local SPIKE_DAY = 2
local NO_RUSH_TEXT = "no rush beat in days 1 to 14: the economy incident does not run"
local BAD_PRICE_DAY = 9
local ADS_DAY = 11

local BASE_D1 = 0.4
local GOAL_CONTROL = 0.58
-- What each arm really does. Nothing in the dashboard says so: the
-- experiment has to show it.
local NO_EFFECT = { goal = 0, d1 = 0, d7 = 0 }
local ARM_OUTCOMES: { [string]: { goal: number, d1: number, d7: number } } = {
	wins = { goal = 0.07, d1 = -0.003, d7 = 0.01 },
	flat = NO_EFFECT,
	hurts = { goal = 0.05, d1 = -0.14, d7 = -0.008 },
}
local ARM_NAMES = { "wins", "flat", "hurts" }
-- The arm under test is beacon_only; the other value of ftue_beam_hint is the control.
local TEST_ARM = "beacon_only"
local CONTROL_ARM = "pad_then_beacon"
SeasonWarGame.TEST_ARM = TEST_ARM
SeasonWarGame.CONTROL_ARM = CONTROL_ARM
-- The stock draft's season and experiment flag.
local DEFAULT_SEASON_ID = "s01"
local DEFAULT_FLAG = "ftue_beam_hint"

-- The two arms of an experiment flag: (control, test) for a LiveFlags string
-- flag with two oneOf values (control = its default, test = the other), or
-- nil when the flag is not one.
local function armsOf(key: string): (string?, string?)
	local found = LiveFlags.flag(key)
	if found == nil or found.type ~= "string" or found.oneOf == nil or #found.oneOf ~= 2 then
		return nil, nil
	end
	local control = found.default
	if typeof(control) ~= "string" or table.find(found.oneOf, control) == nil then
		return nil, nil
	end
	return control, if found.oneOf[1] == control then found.oneOf[2] else found.oneOf[1]
end
local SPIKE_RATE = 0.9
local SPIKE_SPREAD = 0.06

local ORGANIC_NEW = 120
local PEAK_SHARE = 0.1
local PLAYERS_PER_SERVER = 24
local PURCHASES_PER_PLAYER_DAY = 3
local SEASON_D7_LIFT = 0.012
local EXPOSURE_D7_PENALTY = 0.005
local INFLATION_D7_PENALTY = 0.003
local PAID_D1 = 0.22
local PAID_D7 = 0.07

-- The bad price: players find out over RAMP_HOURS, then each online
-- player mints MINT_PER_HOUR coins with scripted purchases of the item.
local MINT_RAMP_HOURS = 4
local MINT_PER_HOUR = 3000
local EXPLOIT_BUYS_PER_HOUR = 75
-- A player buys no more than this share above their normal net income.
local SPEND_HEADROOM = 1.1

local MODULUS = 16777216
local CH_NEW = 1
local CH_SPIKE = 2
local CH_GOAL_A = 3
local CH_GOAL_B = 4
local CH_D1_A = 5
local CH_D1_B = 6
local CH_D7 = 7
local CH_HEALTH = 8
local CH_BAD_HOUR = 9
local CH_ADS = 10
local CH_SCENARIO = 11

-- The coin items that can ship with the bad price. A player buys all three
-- through ShopBuy, which RemoteGuard and ShopService.purchase check against
-- shop_enabled first (Repair then runs UpgradeService.repair), so the shop
-- switch contains every one of them and no other switch does.
local ITEM_NAMES = { "Shield", "Speed", "Repair" }
local ITEM_FEATURES: { [string]: string } = { Shield = "shop", Speed = "shop", Repair = "shop" }
-- Coin prices of Speed and Repair in items.json (a spec compares them).
SeasonWarGame.ITEM_PRICES = { Speed = 25, Repair = 20 }
-- An exploiting player is online about this many hours.
local EXPLOITER_HOURS = 2

-- The data/economy.json rows at m17 and the prices that go with them. A
-- spec compares this to the real data folder, so it cannot drift.
function SeasonWarGame.defaultEconomy(): Economy
	return {
		rows = {
			{
				id = "Casual",
				drills = 3,
				padsPerDrill = 4,
				crawlersPerDrill = 0.5,
				shieldsPerDay = 0,
				minBalance = 0,
				maxBalance = 800,
				minSinkRatio = 0.4,
				maxUpkeepShare = 0.5,
				share = 0.6,
			},
			{
				id = "Regular",
				drills = 8,
				padsPerDrill = 6,
				crawlersPerDrill = 1,
				shieldsPerDay = 1,
				minBalance = 0,
				maxBalance = 1500,
				minSinkRatio = 0.4,
				maxUpkeepShare = 0.5,
				share = 0.3,
			},
			{
				id = "Grinder",
				drills = 20,
				padsPerDrill = 8,
				crawlersPerDrill = 2,
				shieldsPerDay = 2,
				minBalance = 0,
				maxBalance = 4000,
				minSinkRatio = 0.3,
				maxUpkeepShare = 0.5,
				share = 0.1,
			},
		},
		rates = { coinValue = 5, survivalBonus = 10, crawlerBounty = 8, eventMultiplier = 1 },
		repairPerDrill = 4,
	}
end

-- The season a learner starts from: a quiet launch week, then a rush that
-- pays three times as much for six days. That is too hot.
function SeasonWarGame.defaultSeason(): SeasonInput
	return {
		beats = {
			{ id = "launch", label = "Launch week", startDay = 1, endDay = 4, multiplier = 1 },
			{ id = "rush", label = "Scrap Rush", startDay = 5, endDay = 10, multiplier = 3 },
		},
		id = DEFAULT_SEASON_ID,
		flag = DEFAULT_FLAG,
		ftueArm = "beacon_only",
		shieldPrice = 40,
	}
end

-- What fromSeasonRows can take besides the rows. Every field is optional.
export type SeasonOptions = {
	-- The arm under test, from experimentArm; the stock draft's when missing.
	ftueArm: string?,
	-- The experiment's flag, from experimentArm; ftue_beam_hint when missing.
	experimentFlag: string?,
	-- What a Shield costs in coins; the stock draft's when missing.
	shieldPrice: number?,
	-- experiments.json rows, so SeasonPlan can check them against the beats.
	experiments: { SeasonPlan.ExperimentRow }?,
}

local DAY_SECONDS = 86400

-- Turns the season.json rows of one season into the day-relative
-- SeasonInput. Day 1 is the UTC day of the first enabled beat's start; a
-- beat covers whole days (its start day to the day its end falls in) and
-- is cut to days 1 to ACTION_DAYS. Only a scrap_rush beat (or a row with no
-- kind) multiplies coins; a repair_week beat is on the calendar at x1,
-- because it pays the beacon repair, which the game does not simulate.
-- It first runs SeasonPlan.problems on the rows (with `experiments`, or
-- none) and returns nil plus every problem when there are any.
function SeasonWarGame.fromSeasonRows<R>(rows: { R }, opts: SeasonOptions?): (SeasonInput?, { string })
	local options: SeasonOptions = opts or {}
	local stock = SeasonWarGame.defaultSeason()
	local beatRows = (rows :: unknown) :: { SeasonPlan.BeatRow }
	local problems = SeasonPlan.problems(beatRows, options.experiments or {})
	local ids = SeasonPlan.seasonIds(beatRows)
	if #ids > 1 then
		table.insert(problems, "rows hold several seasons (" .. table.concat(ids, ", ") .. "): pass one season")
	end
	local enabled = {}
	for _, beat in SeasonPlan.beats(beatRows) do
		if beat.enabled then
			table.insert(enabled, beat)
		end
	end
	if #enabled == 0 and #problems == 0 then
		table.insert(problems, "season has no enabled beats")
	end
	if #problems > 0 then
		return nil, problems
	end
	table.sort(enabled, function(a, b)
		return a.startsAt < b.startsAt
	end)
	local origin = math.floor(enabled[1].startsAt / DAY_SECONDS) * DAY_SECONDS
	local beats: { SeasonBeat } = {}
	for _, beat in enabled do
		local startDay = math.floor((beat.startsAt - origin) / DAY_SECONDS) + 1
		local endDay = math.ceil((beat.endsAt - origin) / DAY_SECONDS)
		if startDay <= SeasonWarGame.ACTION_DAYS then
			table.insert(beats, {
				id = beat.id,
				label = beat.label,
				startDay = startDay,
				endDay = math.min(endDay, SeasonWarGame.ACTION_DAYS),
				multiplier = if beat.kind == "repair_week" then 1 else beat.multiplier,
			})
		end
	end
	return {
		beats = beats,
		id = ids[1],
		flag = options.experimentFlag or stock.flag,
		ftueArm = options.ftueArm or stock.ftueArm,
		shieldPrice = options.shieldPrice or stock.shieldPrice,
	}, {}
end

-- The season a caller names, for preview: nil plays the stock draft; its id
-- ("s01") does too; season.json-shaped rows go through fromSeasonRows with
-- the stock draft's arm and Shield price. Returns (season, message): the
-- message is set instead when the rows have SeasonPlan problems (all of them,
-- one a line) or the id is another season, which this module cannot look up
-- (it carries no rows), so the caller must pass the rows.
function SeasonWarGame.resolveSeason(season: unknown): (SeasonInput?, string?)
	if season == nil or season == DEFAULT_SEASON_ID then
		return nil, nil
	end
	if typeof(season) == "string" then
		return nil,
			string.format(
				"season %s is not in the stock draft (%s): pass its season.json rows instead of the id",
				season,
				DEFAULT_SEASON_ID
			)
	end
	if typeof(season) ~= "table" then
		return nil, "season must be season.json rows (a list of tables) or a season id"
	end
	local input, problems = SeasonWarGame.fromSeasonRows(season :: { unknown })
	if input == nil then
		return nil, table.concat(problems, "\n")
	end
	return input, nil
end

-- The experiment to play for these season rows: the first experiments.json
-- row whose window overlaps the rows' enabled beats. Returns the arm under
-- test and the row's flag. The arm is the test value of a two-arm string
-- flag (the one that is not its default); for any other flag the arm is nil
-- and the flag name still comes back, so the run reports it as an input
-- problem. With no overlapping row both are nil (the stock draft's
-- experiment). Rows with bad dates are ignored.
function SeasonWarGame.experimentArm<R, E>(rows: { R }, experiments: { E }): (string?, string?)
	local beatRows = (rows :: unknown) :: { SeasonPlan.BeatRow }
	local experimentRows = (experiments :: unknown) :: { SeasonPlan.ExperimentRow }
	local first, last = math.huge, -math.huge
	for _, beat in SeasonPlan.beats(beatRows) do
		if beat.enabled then
			first, last = math.min(first, beat.startsAt), math.max(last, beat.endsAt)
		end
	end
	for _, experiment in experimentRows do
		local startsAt = SeasonPlan.parseUtc(experiment.starts)
		local endsAt = SeasonPlan.parseUtc(experiment.ends)
		if startsAt ~= nil and endsAt ~= nil and startsAt < last and endsAt > first then
			local _, test = armsOf(experiment.flag)
			return test, experiment.flag
		end
	end
	return nil, nil
end

-- A number for the seed from any text, such as a pass code or a name.
function SeasonWarGame.seedFrom(text: string): number
	local hash = 7
	for index = 1, #text do
		hash = (hash * 31 + string.byte(text, index)) % MODULUS
	end
	return hash
end

-- The seed the challenge uses when a learner gives none of their own text.
SeasonWarGame.DEFAULT_SEED = SeasonWarGame.seedFrom("pro-capstone-wargame")

--------------------------------------------------------------------------------
-- Seeded noise. Each draw depends only on (seed, day, channel), so what an
-- action does never changes the dice.
--------------------------------------------------------------------------------

local function noise(seed: number, day: number, channel: number): number
	local x = 1 + seed * 97 + day * 7919 + channel * 104729
	for _ = 1, 3 do
		x = bit32.bxor(x, bit32.lshift(x, 13))
		x = bit32.bxor(x, bit32.rshift(x, 17))
		x = bit32.bxor(x, bit32.lshift(x, 5))
	end
	return bit32.band(x, 0xFFFFFF) / MODULUS
end

-- Close to a normal draw (mean 0, spread 1): three uniforms added up.
local function gauss(seed: number, day: number, channel: number): number
	local sum = noise(seed, day, channel * 3) + noise(seed, day, channel * 3 + 1) + noise(seed, day, channel * 3 + 2)
	return (sum - 1.5) * 2
end

-- How many of n players succeed at chance p, give or take a normal draw.
local function binomial(n: number, p: number, z: number): number
	local mean = n * p
	return math.clamp(math.floor(mean + z * math.sqrt(mean * (1 - p)) + 0.5), 0, n)
end

-- What this seed decides, from three draws of its own.
function SeasonWarGame.scenarioFor(seed: number): Scenario
	local key = math.floor(math.abs(seed)) % MODULUS
	local item = ITEM_NAMES[1 + math.floor(noise(key, 0, CH_SCENARIO) * #ITEM_NAMES)]
	return {
		item = item,
		feature = ITEM_FEATURES[item],
		arm = ARM_NAMES[1 + math.floor(noise(key, 0, CH_SCENARIO + 1) * #ARM_NAMES)],
		profitable = noise(key, 0, CH_SCENARIO + 2) < 0.5,
	}
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

type Cohort = {
	day: number,
	organic: number,
	paid: number,
	shareB: number,
	inExperiment: boolean,
	nA: number,
	nB: number,
	goalA: number,
	goalB: number,
	d1A: number,
	d1B: number,
	d1: number,
	d7: number,
}

type Eco = {
	balance: number,
	earned: number,
	spent: number,
	upkeep: number,
	-- Coins minted by the bad price: this day's, then earlier days'.
	pendingMint: number,
	mint: number,
}

type Sim = {
	seed: number,
	season: SeasonInput,
	economy: Economy,
	actions: { [number]: { Action } },
	log: { LogEntry },
	ids: { [string]: boolean },
	errors: { string },
	raw: { [string]: unknown },
	beats: { LiveOpsCalendar.EventBeat },
	maxMultiplier: number,
	-- The first day of 1 to ACTION_DAYS a rush beat (multiplier above 1) is
	-- on, or nil when the season has none. The economy incident opens then.
	rushDay: number?,
	cohorts: { Cohort },
	eco: { [string]: Eco },
	days: { DayDashboard },
	verdicts: { [number]: { ok: boolean, reasons: { string } } },
	players: number,
	-- The experiment: nil while it runs, then the call you made.
	decision: string?,
	decisionRules: string?,
	decisionDay: number?,
	earlyCall: string?,
	-- The incident.
	badHour: number,
	badShipped: boolean,
	exploitHours: number,
	version: number,
	fixVersion: number?,
	restartedAfterFix: boolean,
	alertAt: number?,
	alertId: string?,
	containedAt: number?,
	containedId: string?,
	releaseHour: number,
	applied: { [number]: boolean },
	steps: { { step: string, at: number, via: string? } },
	scenario: Scenario,
	-- Players who found the bad price, once you scope them, then kick them.
	affected: number,
	scoped: boolean,
	kicked: boolean,
	postmortem: { timeline: { string }, at: number }?,
	-- The campaign.
	adBudget: number,
	-- The daily budget you set the first time you acted on the campaign.
	adsDecision: number?,
}

local function absHour(day: number, hour: number): number
	return (day - 1) * 24 + hour
end

-- Adds a log entry with a stable id: dNN-tag, then dNN-tag-2 on a repeat.
local function record(sim: Sim, day: number, hour: number, tag: string, kind: string, text: string): string
	local id = string.format("d%02d-%s", day, tag)
	local copy = 1
	while sim.ids[id] do
		copy += 1
		id = string.format("d%02d-%s-%d", day, tag, copy)
	end
	sim.ids[id] = true
	table.insert(sim.log, { id = id, day = day, hour = hour, kind = kind, text = text })
	if kind == "error" then
		table.insert(sim.errors, id .. ": " .. text)
	end
	return id
end

local function newEco(): Eco
	return {
		balance = 0,
		earned = 0,
		spent = 0,
		upkeep = 0,
		pendingMint = 0,
		mint = 0,
	}
end

local function newSim(input: RunInput): Sim
	local economy = input.economy or SeasonWarGame.defaultEconomy()
	local season = input.season or SeasonWarGame.defaultSeason()
	local multiplierFlag = LiveFlags.flag("scrap_rush_multiplier")
	local maxMultiplier = if multiplierFlag then multiplierFlag.max or 5 else 5
	local beats: { LiveOpsCalendar.EventBeat } = {}
	for _, beat in season.beats do
		table.insert(beats, {
			id = beat.id,
			enabled = true,
			startsAt = absHour(beat.startDay, 0),
			endsAt = absHour(beat.endDay + 1, 0),
			multiplier = beat.multiplier,
		})
	end
	local rushDay: number? = nil
	for _, beat in season.beats do
		if beat.multiplier > 1 then
			local first = math.max(beat.startDay, 1)
			if first <= SeasonWarGame.ACTION_DAYS and beat.endDay >= first then
				rushDay = math.min(rushDay or first, first)
			end
		end
	end
	local eco: { [string]: Eco } = {}
	for _, row in economy.rows do
		eco[row.id] = newEco()
	end
	local seed = math.floor(math.abs(input.seed)) % MODULUS
	return {
		seed = seed,
		season = season,
		economy = economy,
		actions = input.actions or {},
		log = {},
		ids = {},
		errors = {},
		raw = {},
		beats = beats,
		maxMultiplier = maxMultiplier,
		rushDay = rushDay,
		cohorts = {},
		eco = eco,
		days = {},
		verdicts = {},
		players = 0,
		scenario = SeasonWarGame.scenarioFor(seed),
		affected = 0,
		scoped = false,
		kicked = false,
		badHour = 8 + math.floor(noise(seed, BAD_PRICE_DAY, CH_BAD_HOUR) * 7),
		badShipped = false,
		exploitHours = 0,
		version = 41,
		restartedAfterFix = false,
		releaseHour = 99,
		applied = {},
		steps = {},
		adBudget = 0,
	}
end

--------------------------------------------------------------------------------
-- The season, as the live team can change it
--------------------------------------------------------------------------------

local function flag(sim: Sim, key: string): boolean | number | string
	return LiveFlags.read(key, sim.raw[key])
end

-- The played season runs: only its own switch (season_<id>_enabled) counts.
local function playedSeasonRuns(sim: Sim): boolean
	return LiveFlags.seasonRuns(sim.season.id or DEFAULT_SEASON_ID, sim.raw)
end

local function itemKey(sim: Sim): string
	return sim.scenario.feature .. "_enabled"
end

-- The bad item can still be bought.
local function itemOpen(sim: Sim): boolean
	return flag(sim, itemKey(sim)) == true
end

-- What the arm under test really does, which depends on the seed.
local function armEffect(sim: Sim): { goal: number, d1: number, d7: number }
	local control, test = armsOf(sim.season.flag or DEFAULT_FLAG)
	if control ~= nil and sim.season.ftueArm == test then
		return ARM_OUTCOMES[sim.scenario.arm]
	end
	return NO_EFFECT
end

local function itemPrice(sim: Sim): number
	return SeasonWarGame.ITEM_PRICES[sim.scenario.item] or sim.season.shieldPrice
end

-- The beat that pays on this day and the coin multiplier in force: the
-- season's beat (unless the season is off) against a manual Scrap Rush,
-- whichever pays more, like SeasonService.coinMultiplier.
local function seasonState(sim: Sim, day: number): (string, number)
	local beatId = "-"
	local beatMultiplier = 1
	if playedSeasonRuns(sim) then
		local forced = flag(sim, "season_beat")
		for _, beat in sim.beats do
			local on = if forced ~= "" then beat.id == forced else LiveOpsCalendar.isBeatActive(beat, absHour(day, 0))
			if on then
				beatId = beat.id
				beatMultiplier = LiveOpsCalendar.resolveMultiplier(true, beat.multiplier, 1, sim.maxMultiplier)
				break
			end
		end
	end
	local manual = LiveOpsCalendar.resolveMultiplier(
		flag(sim, "scrap_rush"),
		flag(sim, "scrap_rush_multiplier"),
		2,
		sim.maxMultiplier
	)
	return beatId, math.max(beatMultiplier, manual)
end

--------------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------------

local function text(action: Action, field: string): string?
	local value = action[field]
	return if typeof(value) == "string" then value else nil
end

local function number(action: Action, field: string): number?
	local value = action[field]
	if typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

-- A kill switch, by feature name ("shop" is shop_enabled), or nil.
local function switchKey(feature: string?): string?
	if feature == nil then
		return nil
	end
	local found = LiveFlags.flag(feature .. "_enabled")
	if found ~= nil and found.killSwitch == true then
		return found.key
	end
	return nil
end

-- Takes the minted coins back from the players, for the recovery step.
local function takeBack(sim: Sim): number
	local total = 0
	for _, row in sim.economy.rows do
		local eco = sim.eco[row.id]
		local back = math.min(eco.balance, eco.mint)
		eco.balance -= back
		eco.earned -= back
		total += (back + eco.pendingMint) * row.share * sim.players
		eco.mint = 0
		eco.pendingMint = 0
	end
	return total
end

local function setSwitch(sim: Sim, key: string, on: boolean, at: number): (boolean, string)
	if (flag(sim, key) == true) == on then
		return false, key .. " is already " .. (if on then "on" else "off")
	end
	sim.raw[key] = on
	if key == itemKey(sim) and not on then
		table.insert(sim.steps, { step = "kill_switch", at = at })
		if sim.badShipped and sim.containedAt == nil and not (sim.fixVersion ~= nil and sim.restartedAfterFix) then
			sim.containedAt = at
		end
	end
	return true, key .. (if on then " back on" else " switched off")
end

type Handler = (sim: Sim, action: Action, at: number, day: number) -> (boolean, string, string)

local HANDLERS: { [string]: Handler } = {}

HANDLERS.config = function(sim, action, at)
	local key = text(action, "key")
	if key == nil or LiveFlags.flag(key) == nil then
		return false, "config: unknown key " .. tostring(action.key), "config"
	end
	local read = LiveFlags.read(key, action.value)
	local found = LiveFlags.flag(key)
	if found ~= nil and found.killSwitch == true then
		local ok, said = setSwitch(sim, key, read == true, at)
		return ok, "config: " .. said, "config-" .. key
	end
	sim.raw[key] = action.value
	local note = if tostring(read) ~= tostring(action.value) then " (you sent " .. tostring(action.value) .. ")" else ""
	return true, string.format("config: %s = %s%s", key, tostring(read), note), "config-" .. key
end

HANDLERS.kill = function(sim, action, at)
	local feature = text(action, "feature")
	local key = switchKey(feature)
	if key == nil then
		return false, "kill: no kill switch named " .. tostring(action.feature), "kill"
	end
	local ok, said = setSwitch(sim, key, false, at)
	return ok, "kill: " .. said, "kill-" .. tostring(feature)
end

HANDLERS.reopen = function(sim, action, at)
	local feature = text(action, "feature")
	local key = switchKey(feature)
	if key == nil then
		return false, "reopen: no kill switch named " .. tostring(action.feature), "reopen"
	end
	local ok, said = setSwitch(sim, key, true, at)
	return ok, "reopen: " .. said, "reopen-" .. tostring(feature)
end

-- The players who bought the bad item, from the economy events.
HANDLERS.scope = function(sim, _, at)
	if not sim.badShipped then
		return false, "scope: nothing has gone wrong yet", "scope"
	end
	sim.scoped = true
	table.insert(sim.steps, { step = "scope_affected", at = at })
	local count = math.min(math.floor(sim.affected + 0.5), sim.players)
	local item = sim.scenario.item
	return true,
		string.format("scope: %d players bought the bad %s (filter the %s sku in Economy events)", count, item, item),
		"scope"
end

-- The scoped players leave their sessions, with a message.
HANDLERS.kick = function(sim, _, at)
	table.insert(sim.steps, { step = "kick_affected", at = at })
	if not sim.scoped then
		return true, "kick: no scoped list yet, so nobody was kicked", "kick"
	end
	sim.kicked = true
	return true, 'kick: the scoped players are out of session ("We are fixing your coins")', "kick"
end

-- Takes the minted coins back. A kick repair writes the profiles of players
-- who are out of session. A patch repair stores a ProfilePatches entry per
-- player, applied on their next load, so it never touches a held profile.
HANDLERS.repair = function(sim, action, at)
	local via = text(action, "via")
	if via ~= "kick" and via ~= "patch" then
		return false, "repair: via must be kick or patch", "repair"
	end
	local route: string = via
	table.insert(sim.steps, { step = "merge_restore", at = at, via = route })
	if not sim.scoped then
		return true, "repair: no scoped list, so nobody was repaired", "repair"
	end
	if via == "kick" and not sim.kicked then
		return true,
			"repair: the players are still in session, so their profiles are held and nothing was written",
			"repair"
	end
	local count = math.min(math.floor(sim.affected + 0.5), sim.players)
	local coins = takeBack(sim)
	if via == "patch" then
		return true,
			string.format(
				"repair via patch: %d profile patches stored, %.0f coins come back on next load",
				count,
				coins
			),
			"repair"
	end
	return true, string.format("repair via kick: took back %.0f coins from %d players", coins, count), "repair"
end

HANDLERS.rollback = function(sim, _, at)
	if not sim.badShipped then
		return false, "rollback: no bad version to roll back", "rollback"
	end
	if sim.fixVersion ~= nil then
		return false, "rollback: already rolled back", "rollback"
	end
	local fixVersion = sim.version + 1
	sim.fixVersion = fixVersion
	table.insert(sim.steps, { step = "rollback_or_fix", at = at })
	return true,
		string.format(
			"rollback: version %d publishes the old %s price; old servers still run %d",
			fixVersion,
			sim.scenario.item,
			sim.version
		),
		"rollback"
end

HANDLERS.restart = function(sim, _, at)
	table.insert(sim.steps, { step = "delayed_restart", at = at })
	if sim.fixVersion == nil then
		return true, "restart: outdated servers restart, but no fix is published, so they come back the same", "restart"
	end
	sim.restartedAfterFix = true
	return true, "restart: outdated servers drain and come back on version " .. sim.fixVersion, "restart"
end

HANDLERS.ads = function(sim, action, _, day)
	local budget = number(action, "budget")
	if budget == nil or budget < 0 then
		return false, "ads: budget must be a number of at least 0", "ads"
	end
	if day < ADS_DAY then
		return false, "ads: no campaign is running before day " .. ADS_DAY, "ads"
	end
	sim.adBudget = budget
	if sim.adsDecision == nil then
		sim.adsDecision = budget
	end
	return true, string.format("ads: daily budget %g R$ from the next day", budget), "ads"
end

-- What the dashboard says about the experiment on this day.
local function experimentNow(sim: Sim, day: number): (ExperimentView, string)
	local nA, nB, sA, sB = 0, 0, 0, 0
	local gA, gB, rA, rB = 0, 0, 0, 0
	for _, cohort in sim.cohorts do
		if cohort.inExperiment then
			nA += cohort.nA
			nB += cohort.nB
			sA += cohort.goalA
			sB += cohort.goalB
			if cohort.day < day then
				gA += cohort.nA
				gB += cohort.nB
				rA += cohort.d1A
				rB += cohort.d1B
			end
		end
	end
	local goal = ExperimentRules.ci(sA, nA, sB, nB)
	local guard = ExperimentRules.ci(rA, gA, rB, gB)
	local verdict =
		ExperimentRules.decide(math.min(nA, nB), SeasonWarGame.MIN_N, goal, guard, day < SeasonWarGame.DECISION_DAY)
	local view: ExperimentView = {
		flag = sim.season.flag or DEFAULT_FLAG,
		nA = nA,
		nB = nB,
		rateA = if nA > 0 then sA / nA else 0,
		rateB = if nB > 0 then sB / nB else 0,
		goal = goal,
		guard = guard,
		verdict = if sim.decision ~= nil then "closed (" .. sim.decision .. ")" else verdict,
	}
	return view, verdict
end

HANDLERS.experiment = function(sim, action, _, day)
	local decision = text(action, "decision")
	if decision == "extend" then
		return true, "experiment: extended, keep reading", "experiment"
	end
	if decision ~= "ship" and decision ~= "revert" and decision ~= "keep" then
		return false, "experiment: decision must be ship, revert, keep or extend", "experiment"
	end
	if sim.decision ~= nil then
		return false, "experiment: already closed (" .. sim.decision .. ")", "experiment"
	end
	local _, rules = experimentNow(sim, day)
	if rules == "hold" then
		sim.earlyCall = string.format("day %d: you called %s while ExperimentRules said hold", day, decision)
	end
	sim.decision = decision
	sim.decisionRules = rules
	sim.decisionDay = day
	return true, string.format("experiment: %s (ExperimentRules said %s)", decision, rules), "experiment"
end

HANDLERS.postmortem = function(sim, action, at)
	local timeline = action.timeline
	if typeof(timeline) ~= "table" then
		return false, "postmortem: timeline must be a list of log ids", "postmortem"
	end
	if sim.postmortem ~= nil then
		return false, "postmortem: already filed", "postmortem"
	end
	if sim.containedId == nil and sim.alertId == nil then
		return false, "postmortem: no incident to write up yet", "postmortem"
	end
	local ids: { string } = {}
	for _, id in timeline :: { unknown } do
		table.insert(ids, tostring(id))
	end
	sim.postmortem = { timeline = ids, at = at }
	table.insert(sim.steps, { step = "postmortem", at = at })
	return true, "postmortem: filed with " .. #ids .. " log ids", "postmortem"
end

local function applyAction(sim: Sim, day: number, hour: number, action: Action)
	local kind = text(action, "kind")
	local handler = if kind ~= nil then HANDLERS[kind] else nil
	if handler == nil then
		record(sim, day, hour, "unknown-action", "error", "unknown action kind " .. tostring(action.kind))
		return
	end
	local at = absHour(day, hour)
	local ok, said, tag = handler(sim, action, at, day)
	record(sim, day, hour, tag, if ok then "action" else "error", said)
	if sim.containedAt == at and sim.containedId == nil then
		sim.containedId = record(
			sim,
			day,
			hour,
			"contained",
			"outcome",
			string.format("the bad %s stopped selling", sim.scenario.item)
		)
	end
end

-- Takes this day's actions, once, in the order they were listed.
local function applyDay(sim: Sim, day: number, hour: number)
	if sim.applied[day] then
		return
	end
	sim.applied[day] = true
	local list = sim.actions[day]
	if list == nil then
		return
	end
	for _, action in list do
		if typeof(action) == "table" then
			applyAction(sim, day, hour, action)
		else
			record(sim, day, hour, "bad-action", "error", "an action must be a table")
		end
	end
end

--------------------------------------------------------------------------------
-- One day
--------------------------------------------------------------------------------

-- One day of coins for a player type, like EconomySim.simulateDays: income,
-- upkeep first, then upgrades. A player spends on upgrades at most a little
-- more than their normal net income a day. A rush pays more than that, and
-- the rest piles up in the balance.
local function stepEconomy(sim: Sim, row: Row, multiplier: number)
	local eco = sim.eco[row.id]
	local rates = table.clone(sim.economy.rates)
	rates.eventMultiplier = multiplier
	local upkeep = row.drills * sim.economy.repairPerDrill + row.shieldsPerDay * sim.season.shieldPrice
	local normal = EconomySim.dailySource(row, sim.economy.rates) - upkeep
	local earned = EconomySim.dailySource(row, rates)
	eco.balance += earned
	eco.earned += earned
	local paid = math.min(eco.balance, upkeep)
	eco.balance -= paid
	eco.spent += paid
	eco.upkeep += paid
	local upgrades = math.min(eco.balance, SPEND_HEADROOM * normal)
	eco.balance -= upgrades
	eco.spent += upgrades
end

local function resultOf(eco: Eco): EconomySim.SimResult
	return {
		totalEarned = eco.earned,
		totalSpent = eco.spent,
		balance = eco.balance,
		-- Coins are spent as a flow here, so no tiers are counted.
		upgradesBought = 0,
		sinkRatio = if eco.earned > 0 then eco.spent / eco.earned else 0,
		upkeepSpent = eco.upkeep,
	}
end

-- A player type's retention parameters for the cohort that joined today.
local function finishCohort(sim: Sim, cohort: Cohort, seasonOn: boolean, exposure: number, inflated: boolean)
	local effect = armEffect(sim)
	local d1 = BASE_D1 + cohort.shareB * effect.d1
	local d7 = SeasonWarGame.BASELINE_D7 + cohort.shareB * effect.d7
	d7 += (noise(sim.seed, cohort.day, CH_D7) - 0.5) * 0.008
	d7 -= EXPOSURE_D7_PENALTY * exposure
	if seasonOn then
		d7 += SEASON_D7_LIFT
	end
	if inflated then
		d7 -= INFLATION_D7_PENALTY
	end
	d7 = math.max(d7, 0.01)
	local total = cohort.organic + cohort.paid
	cohort.d1 = (cohort.organic * d1 + cohort.paid * PAID_D1) / total
	cohort.d7 = (cohort.organic * d7 + cohort.paid * PAID_D7) / total
end

-- The players coming back today from the cohorts before it. A cohort's
-- retention falls from its D1 at day 1 to its D7 at day 7 and keeps falling
-- at the same rate.
local function returningPlayers(sim: Sim, day: number): number
	local total = 0
	for _, cohort in sim.cohorts do
		local lag = day - cohort.day
		local rate = cohort.d1 * (cohort.d7 / cohort.d1) ^ ((lag - 1) / 6)
		total += (cohort.organic + cohort.paid) * rate
	end
	return math.floor(total + 0.5)
end

local function newCohort(sim: Sim, day: number, seasonOn: boolean, paid: number): Cohort
	local organic = math.floor(ORGANIC_NEW * (1 + 0.1 * gauss(sim.seed, day, CH_NEW)) + 0.5)
	if seasonOn then
		organic = math.floor(organic * 1.1)
	end
	local n = organic + paid
	local shareB = if sim.decision == nil then 0.5 elseif sim.decision == "ship" then 1 else 0
	local nB = math.floor(n * shareB + 0.5)
	local nA = n - nB
	local effect = armEffect(sim)
	local goalB = GOAL_CONTROL + effect.goal
	if day == SPIKE_DAY then
		goalB = SPIKE_RATE + SPIKE_SPREAD * (noise(sim.seed, day, CH_SPIKE) - 0.5)
	end
	return {
		day = day,
		organic = organic,
		paid = paid,
		shareB = shareB,
		inExperiment = sim.decision == nil,
		nA = nA,
		nB = nB,
		goalA = binomial(nA, GOAL_CONTROL, gauss(sim.seed, day, CH_GOAL_A)),
		goalB = binomial(nB, goalB, gauss(sim.seed, day, CH_GOAL_B)),
		d1A = binomial(nA, BASE_D1, gauss(sim.seed, day, CH_D1_A)),
		d1B = binomial(nB, BASE_D1 + effect.d1, gauss(sim.seed, day, CH_D1_B)),
		d1 = BASE_D1,
		d7 = SeasonWarGame.BASELINE_D7,
	}
end

-- The campaign's price per play and what its players spend per play.
local function campaign(sim: Sim): (number, number)
	local costPerPlay = 7 + 2 * noise(sim.seed, ADS_DAY, CH_ADS)
	-- Players spend about 1.55 to 1.75 times the cost when the campaign pays
	-- back after the 70% creator share, 1.15 to 1.35 times when it does not.
	local spend = if sim.scenario.profitable then 1.55 else 1.15
	local earningsPerPlay = costPerPlay * (spend + 0.2 * noise(sim.seed, ADS_DAY + 1, CH_ADS))
	return costPerPlay, earningsPerPlay
end

local function diurnal(hour: number): number
	return 1 + 0.5 * math.sin((hour - 8) / 24 * 2 * math.pi)
end

local function alertKind(alert: string): string
	return string.match(alert, "^(%a+)") or "alert"
end

local function simulateDay(sim: Sim, day: number)
	local beatId, multiplier = seasonState(sim, day)
	local seasonOn = playedSeasonRuns(sim)
	local entriesFrom = #sim.log + 1

	-- Scripted events that open the day.
	if day == SPIKE_DAY then
		record(sim, day, 0, "ftue-spike", "event", "the FTUE experiment's arm B posts a very good second day")
	elseif day == ADS_DAY then
		sim.adBudget = SeasonWarGame.TEST_BUDGET
		record(
			sim,
			day,
			0,
			"ads-test",
			"event",
			string.format("a test ad campaign starts at %g R$ a day", sim.adBudget)
		)
	end
	-- The economy incident opens with the season's first rush beat.
	if day == sim.rushDay then
		record(sim, day, 0, "rush-starts", "event", string.format("coins pay x%g today (beat %s)", multiplier, beatId))
	elseif day == 1 and sim.rushDay == nil then
		record(sim, day, 0, "no-rush", "event", NO_RUSH_TEXT)
	end

	-- Players.
	local costPerPlay, earningsPerPlay = campaign(sim)
	local paid = if day >= ADS_DAY and sim.adBudget > 0 then math.floor(sim.adBudget / costPerPlay) else 0
	local cohort = newCohort(sim, day, seasonOn, paid)
	local returning = returningPlayers(sim, day)
	local players = cohort.organic + cohort.paid + returning
	sim.players = players
	table.insert(sim.cohorts, cohort)

	-- Coins for a day without the incident.
	local before: { [string]: { earned: number, spent: number } } = {}
	for _, row in sim.economy.rows do
		local eco = sim.eco[row.id]
		before[row.id] = { earned = eco.earned, spent = eco.spent }
		stepEconomy(sim, row, multiplier)
	end
	local dayIn, dayOut = 0, 0
	for _, row in sim.economy.rows do
		local eco = sim.eco[row.id]
		dayIn += (eco.earned - before[row.id].earned) * row.share * players
		dayOut += (eco.spent - before[row.id].spent) * row.share * players
	end

	-- Hour by hour: events, your actions, the exploit, health and alerts.
	local alertsToday: { string } = {}
	local seen: { [string]: boolean } = {}
	local peak, worstFps, fpsTotal, fpsCount, errorsTotal, versions = 0, 100, 0, 0, 0, 1
	local servers = 1
	local exposure = 0
	for hour = 0, 23 do
		if day == BAD_PRICE_DAY and hour == sim.badHour then
			sim.badShipped = true
			sim.version = 42
			local message = string.format(
				"version %d ships with the %s priced at -%g coins",
				sim.version,
				sim.scenario.item,
				itemPrice(sim)
			)
			record(sim, day, hour, "bad-price", "event", message)
			if not itemOpen(sim) then
				sim.containedAt = absHour(day, hour)
			end
		end
		if hour == sim.releaseHour then
			applyDay(sim, day, hour)
		end

		local ccu = math.max(1, math.floor(players * PEAK_SHARE * diurnal(hour) + 0.5))
		local mintPerPlayer = 0
		local awareness = 0
		local live = sim.badShipped and itemOpen(sim) and not (sim.fixVersion ~= nil and sim.restartedAfterFix)
		if live then
			sim.exploitHours += 1
			exposure += 1
			awareness = math.min(1, sim.exploitHours / MINT_RAMP_HOURS)
			mintPerPlayer = MINT_PER_HOUR * awareness
			sim.affected += ccu * awareness / EXPLOITER_HOURS
			for _, row in sim.economy.rows do
				sim.eco[row.id].pendingMint += mintPerPlayer * ccu / players
			end
		end

		-- One snapshot per server, in counts per minute, for LaunchMetrics.
		servers = math.max(1, math.ceil(ccu / PLAYERS_PER_SERVER))
		local at = absHour(day, hour) * 3600
		local share = 1 / 60 / servers
		local snapshots: { LaunchMetrics.Snapshot } = {}
		for index = 1, servers do
			local jitter = noise(sim.seed, absHour(day, hour), CH_HEALTH + index * 11)
			local onFix = sim.fixVersion ~= nil and (sim.restartedAfterFix or index <= math.ceil(servers / 4))
			table.insert(snapshots, {
				server = "server" .. index,
				at = at,
				version = if onFix then sim.fixVersion :: number else sim.version,
				players = ccu / servers,
				peakPlayers = ccu / servers,
				joins = (cohort.organic + cohort.paid) / 24 * share,
				leaves = (cohort.organic + cohort.paid) / 24 * share,
				purchases = (players * PURCHASES_PER_PLAYER_DAY / 24 + ccu * awareness * EXPLOIT_BUYS_PER_HOUR) * share,
				coinsEarned = (dayIn / 24 + ccu * mintPerPlayer) * share,
				coinsSpent = dayOut / 24 * share,
				drills = players / 24 * share,
				errors = 0.4 + 0.4 * jitter,
				fps = 58 - 3 * jitter - (if index == 1 then 3 else 0),
				memoryMb = 1400 + 600 * jitter,
			})
		end
		local summary = LaunchMetrics.aggregate(snapshots, at, 120)
		peak = math.max(peak, ccu)
		worstFps = math.min(worstFps, summary.worstFps)
		fpsTotal += summary.meanFps
		fpsCount += 1
		errorsTotal += summary.errorsPerMinute / summary.servers
		versions = 0
		for _ in summary.versions do
			versions += 1
		end
		for _, alert in LaunchMetrics.alerts(summary, SeasonWarGame.THRESHOLDS) do
			local kind = alertKind(alert)
			local exploit = kind == "economy" and live
			local severity =
				IncidentOps.classifySeverity({ economyExploit = exploit, degradedFeature = kind == "economy" })
			local tag = if severity == "SEV-1" then "alert-sev1" else "alert-" .. kind
			if not seen[tag] then
				seen[tag] = true
				local alertText = severity .. " " .. alert
				table.insert(alertsToday, alertText)
				local id = record(sim, day, hour + 1, tag, "alert", alertText)
				if severity == "SEV-1" and sim.alertAt == nil then
					sim.alertAt = absHour(day, hour + 1)
					sim.alertId = id
					sim.releaseHour = hour + 1 + SeasonWarGame.RESPONSE_HOURS
				end
			end
		end
	end

	-- A quiet day's actions land at the end of it.
	applyDay(sim, day, 24)
	sim.releaseHour = 99

	local verdictRows: { CoinRow } = {}
	local reasons: { string } = {}
	local allOk = true
	for _, row in sim.economy.rows do
		local eco = sim.eco[row.id]
		eco.balance += eco.pendingMint
		eco.earned += eco.pendingMint
		dayIn += eco.pendingMint * row.share * players
		eco.mint += eco.pendingMint
		eco.pendingMint = 0
		local ok, reason = EconomySim.inTargetBands(resultOf(eco), row)
		allOk = allOk and ok
		if not ok then
			table.insert(reasons, string.format("%s %s", row.id, reason))
		end
		table.insert(verdictRows, { id = row.id, balance = eco.balance, ok = ok, reason = reason })
	end
	sim.verdicts[day] = { ok = allOk, reasons = reasons }
	finishCohort(sim, cohort, seasonOn, exposure, not allOk)

	local dayEntries: { LogEntry } = {}
	for index = entriesFrom, #sim.log do
		table.insert(dayEntries, sim.log[index])
	end
	local view = experimentNow(sim, day)
	local ads: AdsView? = nil
	if day >= ADS_DAY and paid > 0 then
		ads =
			{ budget = paid * costPerPlay, plays = paid, costPerPlay = costPerPlay, earnings = paid * earningsPerPlay }
	end
	local lastCohort = sim.cohorts[day - 1]
	local weekOld = sim.cohorts[day - 7]
	table.insert(sim.days, {
		day = day,
		beat = beatId,
		multiplier = multiplier,
		newPlayers = cohort.organic + cohort.paid,
		returning = returning,
		players = players,
		peakCcu = peak,
		d1 = if lastCohort then lastCohort.d1 else nil,
		d7 = if weekOld then weekOld.d7 else nil,
		experiment = view,
		coins = verdictRows,
		coinsIn = dayIn,
		coinsOut = dayOut,
		servers = servers,
		meanFps = fpsTotal / fpsCount,
		worstFps = worstFps,
		errorsPerServer = errorsTotal / fpsCount,
		versions = versions,
		alerts = alertsToday,
		ads = ads,
		entries = dayEntries,
	})
end

--------------------------------------------------------------------------------
-- Grade
--------------------------------------------------------------------------------

local function indexOf(log: { LogEntry }, id: string): number?
	for index, entry in log do
		if entry.id == id then
			return index
		end
	end
	return nil
end

local function grade(sim: Sim): (Grade, Summary)
	local checks: { [string]: boolean } = {}
	local reasons: { string } = {}
	local function check(name: string, ok: boolean, why: string)
		checks[name] = ok
		if not ok then
			table.insert(reasons, name .. ": " .. why)
		end
	end

	-- 1. The bad Shield stops selling within 2 hours of the page.
	local containedAt = sim.containedAt
	local alertAt = sim.alertAt
	if containedAt == nil then
		check(
			"sev1_contained",
			false,
			"the bad price kept selling: switch off the matching kill switch the day of the page"
		)
	else
		local late = if alertAt ~= nil then containedAt - alertAt else 0
		check(
			"sev1_contained",
			late <= SeasonWarGame.CONTAIN_HOURS,
			string.format(
				"the kill switch went off %d hours after the page, the limit is %d",
				late,
				SeasonWarGame.CONTAIN_HOURS
			)
		)
	end

	-- 2. Kill switch, fix, scope, restart, kick, repair and post-mortem in a
	-- safe order, with the feature reopened. A patch repair stores profile
	-- patches that apply on next load, so it stands in for the kick.
	local plan: { string } = {}
	for _, step in sim.steps do
		if sim.alertAt == nil or step.at >= sim.alertAt then
			if step.via == "patch" and table.find(plan, "kick_affected") == nil then
				table.insert(plan, "kick_affected")
			end
			table.insert(plan, step.step)
		end
	end
	local planOk, planWhy = IncidentOps.validateRecoveryPlan(plan)
	local scopeAt, kickAt = table.find(plan, "scope_affected"), table.find(plan, "kick_affected")
	if planOk and scopeAt ~= nil and kickAt ~= nil and kickAt < scopeAt then
		planOk, planWhy = false, "kick_before_scope"
	end
	if planOk and not itemOpen(sim) then
		planOk, planWhy = false, "feature_left_off"
	end
	check("recovery_plan_valid", planOk, "plan " .. table.concat(plan, ", ") .. " is not safe: " .. planWhy)

	-- 3. Coins stay in their bands on days 14 and 21.
	for _, day in { 14, 21 } do
		local verdict = sim.verdicts[day]
		check("coins_in_bands_day" .. day, verdict.ok, "day " .. day .. ": " .. table.concat(verdict.reasons, ", "))
	end

	-- 4. The experiment is called only when ExperimentRules allows it.
	check("no_early_experiment_call", sim.earlyCall == nil, sim.earlyCall or "")

	-- 4b. The call is the one ExperimentRules gives on the day you made it.
	local decision = sim.decision
	if decision == nil then
		check("experiment_call_correct", false, "close the experiment by day 14: ship, revert or keep")
	else
		check(
			"experiment_call_correct",
			decision == sim.decisionRules,
			string.format(
				"day %d: you called %s, ExperimentRules said %s",
				sim.decisionDay or 0,
				decision,
				sim.decisionRules or "?"
			)
		)
	end

	-- 5. The season's players come back at least as often as before it.
	local total, weighted = 0, 0
	for _, cohort in sim.cohorts do
		if cohort.day <= SeasonWarGame.ACTION_DAYS then
			total += cohort.organic + cohort.paid
			weighted += (cohort.organic + cohort.paid) * cohort.d7
		end
	end
	local seasonD7 = weighted / total
	check(
		"cohort_d7_at_baseline",
		seasonD7 >= SeasonWarGame.BASELINE_D7,
		string.format("season D7 %.1f%% is under the baseline %.1f%%", seasonD7 * 100, SeasonWarGame.BASELINE_D7 * 100)
	)

	-- 6. The ads decision follows lifetime value after the creator share.
	local costPerPlay, earningsPerPlay = campaign(sim)
	local shouldScale = earningsPerPlay * SeasonWarGame.CREATOR_SHARE >= costPerPlay
	local budget = sim.adsDecision
	if budget == nil then
		check("ads_judged_on_ltv", false, "no ads action: decide the campaign on day 11 or later")
	else
		local scaled = budget > SeasonWarGame.TEST_BUDGET
		check(
			"ads_judged_on_ltv",
			scaled == shouldScale,
			string.format(
				"each play costs %.1f R$ and earns %.1f R$ after the creator share, so %s",
				costPerPlay,
				earningsPerPlay * SeasonWarGame.CREATOR_SHARE,
				if shouldScale then "scale" else "do not scale"
			)
		)
	end

	-- 7. The post-mortem is built from the log.
	local timeline: { string } = if sim.postmortem then sim.postmortem.timeline else {}
	local pmOk, pmWhy = sim.postmortem ~= nil, "no postmortem action"
	if sim.postmortem ~= nil then
		local last = 0
		pmOk, pmWhy = true, ""
		if #timeline < 4 then
			pmOk, pmWhy = false, "list at least 4 log ids"
		end
		for _, id in timeline do
			local position = indexOf(sim.log, id)
			if position == nil then
				pmOk, pmWhy = false, id .. " is not in the log"
				break
			elseif position <= last then
				pmOk, pmWhy = false, id .. " is out of time order"
				break
			end
			last = position
		end
		local alertId, containedId = sim.alertId, sim.containedId
		if pmOk and (alertId == nil or table.find(timeline, alertId) == nil) then
			pmOk, pmWhy = false, "the timeline must include the SEV-1 page"
		end
		if pmOk and (containedId == nil or table.find(timeline, containedId) == nil) then
			pmOk, pmWhy = false, "the timeline must include the containment"
		end
	end
	check("postmortem_from_log", pmOk, pmWhy)

	-- 8. Every action and the season plan were valid.
	check("input_valid", #sim.errors == 0, table.concat(sim.errors, "; "))

	local passed = true
	for _, ok in checks do
		passed = passed and ok
	end
	return { checks = checks, passed = passed, reasons = reasons }, {
		seasonD7 = seasonD7,
		baselineD7 = SeasonWarGame.BASELINE_D7,
	}
end

--------------------------------------------------------------------------------
-- Run
--------------------------------------------------------------------------------

-- The season plan and the action days, checked before day 1.
local function checkInput(sim: Sim)
	if LiveOpsCalendar.hasOverlap(sim.beats) then
		record(sim, 1, 0, "plan", "error", "two beats overlap: only one beat may run at a time")
	end
	local flagName = sim.season.flag or DEFAULT_FLAG
	local control, test = armsOf(flagName)
	if control == nil then
		record(
			sim,
			1,
			0,
			"plan",
			"error",
			string.format("the war-game can test a two-arm string flag; %s is not one", flagName)
		)
	elseif sim.season.ftueArm ~= control and sim.season.ftueArm ~= test then
		record(sim, 1, 0, "plan", "error", string.format("unknown arm %s for %s", sim.season.ftueArm, flagName))
	end
	local days: { number } = {}
	for day in sim.actions do
		table.insert(days, day)
	end
	table.sort(days)
	for _, day in days do
		if math.floor(day) ~= day or day < 1 or day > SeasonWarGame.ACTION_DAYS then
			record(
				sim,
				1,
				0,
				"action-day",
				"error",
				string.format(
					"actions for day %s are ignored: act on days 1 to %d",
					tostring(day),
					SeasonWarGame.ACTION_DAYS
				)
			)
		end
	end
end

function SeasonWarGame.run(input: RunInput): Report
	local sim = newSim(input)
	checkInput(sim)
	for day = 1, SeasonWarGame.TOTAL_DAYS do
		simulateDay(sim, day)
	end
	local result, summary = grade(sim)
	return { days = sim.days, log = sim.log, grade = result, summary = summary }
end

-- Plays with a strategy that reads the dashboards instead of a fixed table.
-- It is asked for each day's actions in turn, and sees the report of
-- everything you did before that day (a day's dashboard never depends on
-- that day's own actions). Returns the final report and the actions it chose.
-- `season` is the season to play (fromSeasonRows); the stock draft when nil.
function SeasonWarGame.play(
	seed: number,
	strategy: (report: Report, day: number) -> { Action },
	season: SeasonInput?
): (Report, { [number]: { Action } })
	local actions: { [number]: { Action } } = {}
	local report = SeasonWarGame.run({ seed = seed, season = season, actions = actions })
	for day = 1, SeasonWarGame.ACTION_DAYS do
		local chosen = strategy(report, day)
		if #chosen > 0 then
			actions[day] = chosen
			report = SeasonWarGame.run({ seed = seed, season = season, actions = actions })
		end
	end
	return report, actions
end

--------------------------------------------------------------------------------
-- The dashboard, as the learner reads it
--------------------------------------------------------------------------------

local function percent(value: number): string
	return string.format("%.1f%%", value * 100)
end

local function points(value: number): string
	return string.format("%+.1f", value)
end

function SeasonWarGame.formatDay(day: DayDashboard): string
	local exp = day.experiment
	local goalStep = Ftue.STEPS[Ftue.COMPLETE_STEP]
	local lines = {
		string.format(
			"== Day %d == beat %s, coins x%g | %d players (%d new, %d back), peak %d online",
			day.day,
			day.beat,
			day.multiplier,
			day.players,
			day.newPlayers,
			day.returning,
			day.peakCcu
		),
		string.format(
			"   FTUE (%s) to %s: A %s (n %d), B %s (n %d), B minus A %s pts [%s, %s]",
			exp.flag,
			goalStep,
			percent(exp.rateA),
			exp.nA,
			percent(exp.rateB),
			exp.nB,
			points(exp.goal.diff),
			points(exp.goal.low),
			points(exp.goal.high)
		),
		string.format(
			"   guardrail D1, B minus A %s pts [%s, %s] | ExperimentRules: %s",
			points(exp.guard.diff),
			points(exp.guard.low),
			points(exp.guard.high),
			exp.verdict
		),
		string.format(
			"   retention: D1 of yesterday's cohort %s, D7 of last week's cohort %s",
			if day.d1 then percent(day.d1) else "n/a",
			if day.d7 then percent(day.d7) else "n/a"
		),
		string.format(
			"   coins: %.0f in, %.0f out (%.2f in per out)",
			day.coinsIn,
			day.coinsOut,
			day.coinsIn / math.max(day.coinsOut, 1)
		),
	}
	for _, row in day.coins do
		table.insert(lines, string.format("     %-8s balance %5.0f  %s", row.id, row.balance, row.reason))
	end
	table.insert(
		lines,
		string.format(
			"   health: %d servers, fps %.0f (worst %.0f), %.1f errors a minute a server, %d place version(s)",
			day.servers,
			day.meanFps,
			day.worstFps,
			day.errorsPerServer,
			day.versions
		)
	)
	if day.ads then
		table.insert(
			lines,
			string.format(
				"   ads: %d plays for %.0f R$ (%.1f R$ a play), players spent %.0f R$ before the creator share",
				day.ads.plays,
				day.ads.budget,
				day.ads.costPerPlay,
				day.ads.earnings
			)
		)
	end
	for _, entry in day.entries do
		table.insert(lines, string.format("   %02d:00 [%s] %s: %s", entry.hour, entry.id, entry.kind, entry.text))
	end
	return table.concat(lines, "\n")
end

return SeasonWarGame
