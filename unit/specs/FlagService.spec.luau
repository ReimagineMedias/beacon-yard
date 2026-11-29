--!strict

-- The Scrap Rush multiplier, from the two raw config values. A bad value
-- in the config must never be able to break the coin economy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local FlagService = require(ServerStorage.Server.FlagService)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("FlagService.windowedMultiplier", function()
	local window = { startsAt = 1000, endsAt = 2000 }

	it("needs no window: the flag alone decides", function()
		expect(FlagService.windowedMultiplier(true, 3, nil, 5)).toBe(3)
	end)

	it("pays only inside the half-open window [startsAt, endsAt)", function()
		expect(FlagService.windowedMultiplier(true, 3, window, 999)).toBe(1)
		expect(FlagService.windowedMultiplier(true, 3, window, 1000)).toBe(3)
		expect(FlagService.windowedMultiplier(true, 3, window, 1999)).toBe(3)
		expect(FlagService.windowedMultiplier(true, 3, window, 2000)).toBe(1)
	end)

	it("treats an inverted or broken window as off", function()
		expect(FlagService.windowedMultiplier(true, 3, { startsAt = 2000, endsAt = 1000 }, 1500)).toBe(1)
		expect(FlagService.windowedMultiplier(true, 3, { startsAt = 1000, endsAt = 1000 }, 1000)).toBe(1)
		expect(FlagService.windowedMultiplier(true, 3, { startsAt = "soon" }, 1500)).toBe(1)
	end)

	it("never turns on an event whose flag is off", function()
		expect(FlagService.windowedMultiplier(false, 3, window, 1500)).toBe(1)
	end)
end)

describe("FlagService.landedKeys", function()
	it("is empty when the snapshot holds nothing but defaults", function()
		expect(FlagService.landedKeys(function()
			return nil
		end)).toHaveLength(0)
	end)

	it("names a kill switch that is off and a forced beat", function()
		local raw: { [string]: unknown } = { shop_enabled = false, season_beat = "rush-1" }
		local keys = FlagService.landedKeys(function(key: string)
			return raw[key]
		end)
		expect(keys).toContain("shop_enabled")
		expect(keys).toContain("season_beat")
		expect(keys).toHaveLength(2)
	end)

	it("ignores a bad value, which reads as the default", function()
		local raw: { [string]: unknown } = { shop_enabled = "no", scrap_rush_multiplier = "x", season_beat = 5 }
		expect(FlagService.landedKeys(function(key: string)
			return raw[key]
		end)).toHaveLength(0)
	end)
end)

describe("FlagService.multiplier", function()
	it("is 1 when the flag is off or missing", function()
		expect(FlagService.multiplier(nil, nil)).toBe(1)
		expect(FlagService.multiplier(false, 3)).toBe(1)
	end)

	it("counts only the boolean true as on", function()
		expect(FlagService.multiplier("yes", 3)).toBe(1)
		expect(FlagService.multiplier(1, 3)).toBe(1)
	end)

	it("uses the configured number when the event is on", function()
		expect(FlagService.multiplier(true, 3)).toBe(3)
	end)

	it("falls back to the default when the number is not a number", function()
		expect(FlagService.multiplier(true, "x")).toBe(2)
		expect(FlagService.multiplier(true, nil)).toBe(2)
	end)

	it("refuses an infinite number and uses the default", function()
		expect(FlagService.multiplier(true, math.huge)).toBe(2)
		expect(FlagService.multiplier(true, -math.huge)).toBe(2)
		expect(FlagService.multiplier(true, 0 / 0)).toBe(2)
	end)

	it("clamps the number between 1 and the maximum", function()
		expect(FlagService.multiplier(true, 99)).toBe(5)
		expect(FlagService.multiplier(true, 0.2)).toBe(1)
	end)
end)

describe("FlagService.missingKeys", function()
	it("lists the declared keys that have no value, in declared order", function()
		local missing = FlagService.missingKeys({ "a", "b", "c" }, { b = false })
		expect(missing).toEqual({ "a", "c" })
	end)

	it("counts a false or zero value as set", function()
		expect(FlagService.missingKeys({ "a", "b" }, { a = false, b = 0 })).toEqual({})
	end)
end)

describe("FlagService.missingLine", function()
	it("is nil when every key is set", function()
		expect(FlagService.missingLine({})).toBeNil()
		expect(FlagService.missingLine({ "shop_enabled" })).toBe(
			"[Flags] Experience Configs: 1 key not set, using defaults: shop_enabled"
		)
	end)

	it("is one line naming the count and the keys", function()
		expect(FlagService.missingLine({ "shop_enabled", "season_beat" })).toBe(
			"[Flags] Experience Configs: 2 keys not set, using defaults: shop_enabled, season_beat"
		)
	end)
end)

describe("FlagService.windowState", function()
	local window = { startsAt = 1000, endsAt = 2000 }

	it("is unset with no window", function()
		expect(FlagService.windowState(nil, 1500)).toBe("unset")
	end)

	it("is upcoming, active (half-open) or past", function()
		expect(FlagService.windowState(window, 999)).toBe("upcoming")
		expect(FlagService.windowState(window, 1000)).toBe("active")
		expect(FlagService.windowState(window, 1999)).toBe("active")
		expect(FlagService.windowState(window, 2000)).toBe("past")
	end)

	it("is malformed for text dates, a broken table or an inverted window", function()
		expect(FlagService.windowState({ startsAt = "2026-12-05T18:00:00Z", endsAt = "2026-12-05T20:00:00Z" }, 1500)).toBe(
			"malformed"
		)
		expect(FlagService.windowState("soon", 1500)).toBe("malformed")
		expect(FlagService.windowState({ startsAt = 2000, endsAt = 1000 }, 1500)).toBe("malformed")
	end)
end)
