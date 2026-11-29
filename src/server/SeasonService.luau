--!strict

-- The live season (m17). data/season.json is a twelve-week
-- calendar of beats (Scrap Rush weekends, repair weeks); this service
-- runs whichever beat is on now and tells every player. The calendar ships
-- with the game, but the live team steers it without a deploy, through
-- Experience Configs read by FlagService:
--
--   season_s01_enabled = false  stops Season 1: every beat of it (and the tier
--                               track while Config.SEASON_ID is s01; a kill switch)
--   season_s02_enabled = false  the same for Season 2 (a beat's season is
--                               the `season` field of its season.json row,
--                               s01 when it has none)
--   season_beat = "<id>"     runs that beat now, whatever its dates, to
--                            test it on a staging server or to extend it
--   scrap_rush = true        the m14 manual event, still on top
--
-- Beats are chosen with LiveOpsCalendar.isBeatActive and multipliers with
-- resolveMultiplier (the liveops-calendar challenge, finished), so a
-- missing or silly multiplier falls back and is clamped. A beat checks the
-- time every SEASON_TICK_SECONDS and reacts at once to a config change.
-- Every start is one custom event, season_beat, with the beat id as its
-- custom field, so each beat's KPIs can be read against the weeks around it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))
local LiveOpsCalendar = require(Shared:WaitForChild("LiveOpsCalendar"))
local SeasonPlan = require(Shared:WaitForChild("SeasonPlan"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local GameEvents = require(script.Parent.GameEvents)
local FlagService = require(script.Parent.FlagService)
local PlayerState = require(script.Parent.PlayerState)
local Remotes = require(script.Parent.Remotes)

local SeasonService = {}
SeasonService.deps = { "Analytics", "DataService", "FlagService", "PlayerState", "Remotes" }

local beats = SeasonPlan.beats(Content.files().season)
local seasonKeys: { string } = {}
for _, seasonId in SeasonPlan.seasonIds(beats) do
	table.insert(seasonKeys, LiveFlags.seasonKey(seasonId))
end
local current: SeasonPlan.Beat? = nil
local started = false

-- The beat that should run at `now` under the current configs.
function SeasonService.evaluate(now: number): SeasonPlan.Beat?
	local forced = FlagService.value("season_beat")
	for _, beat in beats do
		if not FlagService.seasonEnabled(beat.season) then
			continue
		end
		if typeof(forced) == "string" and forced ~= "" then
			if beat.id == forced then
				return beat
			end
		elseif
			LiveOpsCalendar.isBeatActive({
				id = beat.id,
				enabled = beat.enabled,
				startsAt = beat.startsAt,
				endsAt = beat.endsAt,
				multiplier = beat.multiplier,
			}, now)
		then
			return beat
		end
	end
	return nil
end

function SeasonService.current(): SeasonPlan.Beat?
	return current
end

local function beatMultiplier(kind: string): number
	local beat = current
	if beat == nil or beat.kind ~= kind then
		return 1
	end
	return LiveOpsCalendar.resolveMultiplier(
		true,
		beat.multiplier,
		Config.EVENT_DEFAULT_MULTIPLIER,
		Config.EVENT_MAX_MULTIPLIER
	)
end

-- How many times a coin pickup pays now: a Scrap Rush beat or the manual
-- scrap_rush flag, whichever is higher. They never stack.
function SeasonService.coinMultiplier(): number
	return math.max(beatMultiplier("scrap_rush"), FlagService.coinMultiplier())
end

-- How many times the beacon repair pays now (repair weeks).
function SeasonService.repairMultiplier(): number
	return beatMultiplier("repair_week")
end

local function publish(beat: SeasonPlan.Beat?)
	PlayerState.setAll("season", {
		id = if beat then beat.id else "",
		label = if beat then beat.label else "",
		kind = if beat then beat.kind else "",
		endsAt = if beat then beat.endsAt else 0,
		multiplier = if beat then beatMultiplier(beat.kind) else 1,
	})
end

-- Re-evaluates now; announces a beat that started or ended.
function SeasonService.tick(now: number)
	local nextBeat = SeasonService.evaluate(now)
	local before = current
	local beforeId = if before ~= nil then before.id else ""
	local nextId = if nextBeat ~= nil then nextBeat.id else ""
	if beforeId == nextId then
		return
	end
	current = nextBeat
	publish(nextBeat)
	if nextBeat ~= nil then
		Remotes.fireAll("Feedback", "toast", string.format("%s! x%g", nextBeat.label, beatMultiplier(nextBeat.kind)))
		for _, player in Players:GetPlayers() do
			Analytics.log(player, "season_beat", 1, { nextBeat.id })
		end
	elseif before ~= nil then
		Remotes.fireAll("Feedback", "toast", before.label .. " is over")
	end
end

-- The tier track of Config.SEASON_ID. Play earns season XP (Config.SEASON_XP per game
-- event) while that season's own switch (season_<id>_enabled) is on; each tier in seasonTrack.json
-- unlocks once, pays its reward and logs season_tier_claimed with the tier
-- index, so the season review can read how far players got.
function SeasonService.addXp(player: Player, xp: number): number
	if xp <= 0 or not FlagService.seasonEnabled(Config.SEASON_ID) then
		return 0
	end
	local data = DataService.tryGet(player)
	if data == nil then
		return 0
	end
	local track = data.seasonTrack
	if track.id ~= Config.SEASON_ID then
		-- A new season starts every player's track again.
		track.id = Config.SEASON_ID
		track.xp = 0
		track.tier = 0
	end
	track.xp += xp
	local tiers = Content.files().seasonTrack
	local thresholds = {}
	for _, tier in tiers do
		table.insert(thresholds, tier.xp)
	end
	local reached = SeasonPlan.tiersReached(thresholds, track.xp)
	local claimed = 0
	while track.tier < reached do
		track.tier += 1
		local tier = tiers[track.tier]
		local balance = DataService.addCoins(player, tier.reward)
		Analytics.coinSource(
			player,
			tier.reward,
			balance,
			Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
			"SeasonTier_" .. tier.id
		)
		Analytics.log(player, "season_tier_claimed", track.tier)
		Remotes.get("Feedback")
			:FireClient(player, "toast", string.format("Season tier %d: %s (+%d)", track.tier, tier.label, tier.reward))
		claimed += 1
	end
	PlayerState.set(player, "seasonXp", track.xp)
	PlayerState.set(player, "seasonTier", track.tier)
	return claimed
end

function SeasonService.start()
	if started then
		return
	end
	started = true
	SeasonService.tick(os.time())
	publish(current)
	GameEvents.fired:Connect(function(player: Player, event: string, amount: number)
		local per = Config.SEASON_XP[event]
		if per ~= nil then
			SeasonService.addXp(player, per * amount)
		end
	end)
	-- The FTUE experiment arm, for the client's guide.
	FlagService.variantLoaded:Connect(function(player: Player, arm: string)
		PlayerState.set(player, "ftueVariant", arm)
	end)
	-- A snapshot that loaded before this connection still counts.
	for _, player in Players:GetPlayers() do
		PlayerState.set(player, "ftueVariant", FlagService.ftueVariant(player))
	end
	FlagService.changed:Connect(function(key: string)
		if key == "season_beat" or table.find(seasonKeys, key) ~= nil then
			SeasonService.tick(os.time())
		end
	end)
	Players.PlayerAdded:Connect(function()
		publish(current)
	end)
	task.spawn(function()
		while true do
			task.wait(Config.SEASON_TICK_SECONDS)
			SeasonService.tick(os.time())
		end
	end)
end

return SeasonService
