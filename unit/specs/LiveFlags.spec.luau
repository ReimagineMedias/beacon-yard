--!strict

-- Live flags fall back or clamp on bad values, and a kill switch is on
-- unless it is exactly false.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LiveFlags = require(ReplicatedStorage.Shared.LiveFlags)
local IncidentOps = require(ReplicatedStorage.Shared.IncidentOps)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("LiveFlags.pausedMessage", function()
	it("gives each switch a player can hit its own text", function()
		expect(LiveFlags.pausedMessage("shop")).toBe("Shop is paused for maintenance")
		expect(LiveFlags.pausedMessage("upgrades")).toBe("Upgrades are paused for a moment")
		expect(LiveFlags.pausedMessage("quests")).toBe("Quest rewards are paused for a moment")
		expect(LiveFlags.pausedMessage("coop")).toBe("The beacon repair is paused for a moment")
	end)

	it("falls back to a general text and refuses an unknown feature", function()
		expect(LiveFlags.pausedMessage("metrics")).toBe("That is paused for a moment")
		expect(function()
			LiveFlags.pausedMessage("teleport")
		end).toThrow()
	end)
end)

describe("LiveFlags.read", function()
	it("keeps a kill switch on unless it is exactly false", function()
		expect(LiveFlags.read("shop_enabled", nil)).toBe(true)
		expect(LiveFlags.read("shop_enabled", "false")).toBe(true)
		expect(LiveFlags.read("shop_enabled", 0)).toBe(true)
		expect(LiveFlags.read("shop_enabled", false)).toBe(false)
	end)

	it("reads every kill switch the way the incidents runbook reads the shop", function()
		local samples: { unknown } = { true, false, "false", "true", 0, 1 }
		for _, raw in samples do
			for _, key in LiveFlags.killSwitches() do
				expect(LiveFlags.read(key, raw)).toBe(IncidentOps.isShopEnabled(raw))
			end
		end
		expect(LiveFlags.read("shop_enabled", nil)).toBe(IncidentOps.isShopEnabled(nil))
	end)

	it("clamps numbers and refuses NaN", function()
		expect(LiveFlags.read("scrap_rush_multiplier", 99)).toBe(5)
		expect(LiveFlags.read("scrap_rush_multiplier", 0.5)).toBe(1)
		expect(LiveFlags.read("scrap_rush_multiplier", 0 / 0)).toBe(2)
		expect(LiveFlags.read("scrap_rush_multiplier", "3")).toBe(2)
	end)

	it("uses the default for the wrong type", function()
		expect(LiveFlags.read("scrap_rush", "yes")).toBe(false)
		expect(LiveFlags.read("season_beat", 5)).toBe("")
		expect(LiveFlags.read("season_beat", "rush-1")).toBe("rush-1")
	end)

	it("reads a window only when it is finite and not inverted", function()
		expect(LiveFlags.window({ startsAt = 10, endsAt = 20 })).toEqual({ startsAt = 10, endsAt = 20 })
		expect(LiveFlags.window({ startsAt = 20, endsAt = 10 })).toBeNil()
		expect(LiveFlags.window({ startsAt = 10, endsAt = math.huge })).toBeNil()
		expect(LiveFlags.window("tomorrow")).toBeNil()
		expect(LiveFlags.inWindow({ startsAt = 10, endsAt = 20 }, 20)).toBe(false)
	end)

	it("keeps the FTUE arm to its two values", function()
		expect(LiveFlags.read("ftue_beam_hint", "beacon_only")).toBe("beacon_only")
		expect(LiveFlags.read("ftue_beam_hint", "rainbow")).toBe("pad_then_beacon")
		expect(LiveFlags.read("ftue_beam_hint", nil)).toBe("pad_then_beacon")
	end)

	it("errors on a key nobody declared", function()
		expect(function()
			LiveFlags.read("shop_enabeld", true)
		end).toThrow("unknown flag shop_enabeld")
	end)

	it("has a kill switch for each season, on by default", function()
		expect(LiveFlags.seasonKey("s02")).toBe("season_s02_enabled")
		local flag = LiveFlags.flag("season_s02_enabled")
		expect(flag ~= nil and flag.killSwitch).toBe(true)
		expect(LiveFlags.read("season_s02_enabled", nil)).toBe(true)
		expect(LiveFlags.read("season_s02_enabled", false)).toBe(false)
		expect(LiveFlags.read("season_s01_enabled", false)).toBe(false)
		expect(LiveFlags.killSwitches()).toContain("season_s02_enabled")
	end)

	it("stops a season only through its own switch", function()
		-- The tier track of Season 2 (Config.SEASON_ID = "s02") asks about s02.
		expect(LiveFlags.seasonRuns("s02", { season_s02_enabled = false })).toBe(false)
		expect(LiveFlags.seasonRuns("s02", { season_s01_enabled = false })).toBe(true)
		expect(LiveFlags.seasonRuns("s01", { season_s01_enabled = false })).toBe(false)
		expect(LiveFlags.seasonRuns("s01", { season_s02_enabled = false })).toBe(true)
		expect(LiveFlags.seasonRuns("s02", {})).toBe(true)
		expect(LiveFlags.seasonRuns("s02", { season_s02_enabled = "no" })).toBe(true)
		expect(LiveFlags.seasonRuns("s99", { season_s99_enabled = false })).toBe(true)
	end)

	it("lists the kill switches", function()
		local keys = LiveFlags.killSwitches()
		expect(keys).toContain("shop_enabled")
		expect(keys).toContain("metrics_enabled")
		expect(keys).never.toContain("scrap_rush")
	end)
end)
