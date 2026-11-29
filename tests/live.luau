--!strict

-- Playtest checks for the live season (m17). The server suite (init.luau)
-- calls this after the design checks. Checks that set Experience Config
-- values use ConfigService:SetTestingValue, which only this server sees,
-- and clear them again; they skip when Experience Configs did not load.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LaunchMetrics = require(Shared:WaitForChild("LaunchMetrics"))
local SeasonPlan = require(Shared:WaitForChild("SeasonPlan"))

type Helpers = {
	expect: (name: string, ok: boolean, reason: string) -> (),
	skip: (name: string, reason: string) -> (),
	waitFor: (seconds: number, predicate: () -> boolean) -> boolean,
	coinValue: (player: Player) -> number,
}

local function serverModule(name: string): ModuleScript
	local child = ServerScriptService:WaitForChild("Server"):WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

local FlagService = require(serverModule("FlagService")) :: {
	available: () -> boolean,
	refresh: () -> (),
	value: (key: string) -> boolean | number | string,
	enabled: (feature: string) -> boolean,
	seasonEnabled: (seasonId: string?) -> boolean,
	startSeconds: () -> number,
}
local SeasonService = require(serverModule("SeasonService")) :: {
	addXp: (player: Player, xp: number) -> number,
	evaluate: (now: number) -> { id: string }?,
	tick: (now: number) -> (),
	current: () -> { id: string }?,
	coinMultiplier: () -> number,
}
local ShopService = require(serverModule("ShopService")) :: {
	purchase: (player: Player, item: unknown) -> (),
}
local RemoteGuard = require(serverModule("RemoteGuard")) :: {
	check: (name: string, player: Player, args: { unknown }, count: number) -> (boolean, string?),
}
local MetricsFeed = require(serverModule("MetricsFeed")) :: {
	snapshot: () -> unknown,
}
local PlayerState = require(serverModule("PlayerState")) :: {
	get: (
		player: Player
	) -> { season: { id: string }, ftueVariant: string, seasonXp: number, onboardingStep: number, drills: number },
}
local DataService = require(serverModule("DataService")) :: {
	get: (player: Player) -> { onboardingStep: number, drills: number },
	syncState: (player: Player) -> (),
}
local TestHooks = require(serverModule("TestHooks")) :: {
	resetOnboarding: (player: Player) -> boolean,
}

return function(player: Player, helpers: Helpers)
	local expect = helpers.expect

	-- Experience Configs load in their own thread, so start() must not wait
	-- for them (an unpublished place waits about 30 s before it gives up).
	expect(
		"flag_start_fast",
		FlagService.startSeconds() < 1,
		string.format("FlagService.start took %.2f s", FlagService.startSeconds())
	)

	-- With no config set, every kill switch is on and numbers have defaults.
	if not FlagService.available() then
		expect(
			"live_flag_defaults",
			FlagService.enabled("shop") and FlagService.value("scrap_rush_multiplier") == 2,
			"defaults did not hold without Experience Configs"
		)
	end

	-- The calendar picks the right beat for a date, with no config forcing.
	local inRush = SeasonPlan.parseUtc("2026-12-05T12:00Z") :: number
	local between = SeasonPlan.parseUtc("2026-12-07T12:00Z") :: number
	local rushBeat = SeasonService.evaluate(inRush)
	local noBeat = SeasonService.evaluate(between)
	if FlagService.value("season_beat") ~= "" or FlagService.value("season_s01_enabled") ~= true then
		helpers.skip("season_calendar", "this experience's configs force or stop the season")
	else
		expect(
			"season_calendar",
			rushBeat ~= nil and rushBeat.id == "rush-1" and noBeat == nil,
			string.format(
				"in rush: %s, between: %s",
				tostring(rushBeat and rushBeat.id),
				tostring(noBeat and noBeat.id)
			)
		)
	end

	-- The FTUE experiment arm is one of the two the experiment defines.
	local arm = PlayerState.get(player).ftueVariant
	expect("ftue_arm", arm == "pad_then_beacon" or arm == "beacon_only", "arm was " .. tostring(arm))

	-- ResetOnboarding puts a finished player back at step 0 with no drills,
	-- in the profile, the attribute and the replicated state; the check
	-- puts the old values back after.
	local profile = DataService.get(player)
	local oldStep, oldDrills = profile.onboardingStep, profile.drills
	profile.onboardingStep, profile.drills = 5, 4
	local resetOk = TestHooks.resetOnboarding(player)
	local replicated = PlayerState.get(player)
	local wasReset = resetOk
		and profile.onboardingStep == 0
		and profile.drills == 0
		and player:GetAttribute("OnboardingStep") == 0
		and replicated.onboardingStep == 0
		and replicated.drills == 0
	local seen = string.format(
		"reset=%s step=%d drills=%d attribute=%s",
		tostring(resetOk),
		profile.onboardingStep,
		profile.drills,
		tostring(player:GetAttribute("OnboardingStep"))
	)
	profile.onboardingStep, profile.drills = oldStep, oldDrills
	player:SetAttribute("OnboardingStep", oldStep)
	DataService.syncState(player)
	expect("onboarding_reset", wasReset, seen)

	-- Season XP lands on the track while Season 1 is on.
	if FlagService.value("season_s01_enabled") == true then
		local before = PlayerState.get(player).seasonXp
		SeasonService.addXp(player, 1)
		local moved = helpers.waitFor(1, function()
			return PlayerState.get(player).seasonXp >= before + 1
		end)
		expect("season_track_xp", moved, "season XP did not reach PlayerState")
	else
		helpers.skip("season_track_xp", "season_s01_enabled is off in this experience")
	end

	-- The feed's snapshot is complete enough for the dashboard to read.
	expect("metrics_snapshot", LaunchMetrics.read(MetricsFeed.snapshot()) ~= nil, "MetricsFeed.snapshot is incomplete")

	if not FlagService.available() then
		local reason = "Experience Configs did not load in this place"
		helpers.skip("kill_switch_shop", reason)
		helpers.skip("season_forced", reason)
		helpers.skip("season_switch_s02", reason)
		return
	end
	local ConfigService = game:GetService("ConfigService")

	-- The shop kill switch closes the shop within one config read: a coin
	-- purchase changes nothing, a ShopBuy from the client stops at the
	-- guard (which toasts "Shop is paused for maintenance"), and opening it
	-- again restores it.
	local coinsBefore = helpers.coinValue(player)
	ConfigService:SetTestingValue("shop_enabled", false)
	FlagService.refresh()
	local closed = not FlagService.enabled("shop")
	ShopService.purchase(player, "Shield")
	local _, guardReason = RemoteGuard.check("ShopBuy", player, { "Shield" }, 1)
	local unchanged = helpers.coinValue(player) == coinsBefore and guardReason == "off"
	ConfigService:ClearTestingValue("shop_enabled")
	FlagService.refresh()
	expect(
		"kill_switch_shop",
		closed and unchanged and FlagService.enabled("shop"),
		string.format(
			"closed=%s unchanged=%s guard=%s reopened=%s",
			tostring(closed),
			tostring(unchanged),
			tostring(guardReason),
			tostring(FlagService.enabled("shop"))
		)
	)

	-- Each season has its own kill switch: season_s02_enabled off stops only
	-- Season 2, Season 1 and a season with no switch stay on.
	ConfigService:SetTestingValue("season_s02_enabled", false)
	FlagService.refresh()
	local s2Off = not FlagService.seasonEnabled("s02")
	local s1On = FlagService.seasonEnabled() and FlagService.seasonEnabled("s01")
	local unknownOn = FlagService.seasonEnabled("s99")
	ConfigService:ClearTestingValue("season_s02_enabled")
	FlagService.refresh()
	expect(
		"season_switch_s02",
		s2Off and s1On and unknownOn and FlagService.seasonEnabled("s02"),
		string.format("s02 off=%s s01 on=%s unknown on=%s", tostring(s2Off), tostring(s1On), tostring(unknownOn))
	)

	-- season_beat forces a beat now; clearing it returns to the calendar.
	ConfigService:SetTestingValue("season_beat", "rush-1")
	FlagService.refresh()
	SeasonService.tick(os.time())
	local forced = SeasonService.current()
	local multiplier = SeasonService.coinMultiplier()
	local shown = helpers.waitFor(1, function()
		return PlayerState.get(player).season.id == "rush-1"
	end)
	ConfigService:ClearTestingValue("season_beat")
	FlagService.refresh()
	SeasonService.tick(os.time())
	expect(
		"season_forced",
		forced ~= nil and forced.id == "rush-1" and multiplier == 2 and shown,
		string.format("forced=%s multiplier=%g shown=%s", tostring(forced and forced.id), multiplier, tostring(shown))
	)
end
