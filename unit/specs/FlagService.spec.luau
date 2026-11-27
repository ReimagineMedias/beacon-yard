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

	it("refuses NaN and uses the default", function()
		expect(FlagService.multiplier(true, 0 / 0)).toBe(2)
	end)

	it("clamps the number between 1 and the maximum", function()
		expect(FlagService.multiplier(true, 99)).toBe(5)
		expect(FlagService.multiplier(true, 0.2)).toBe(1)
	end)
end)

describe("FlagService.effectiveMultiplier", function()
	it("is the default 1 until the snapshot has loaded", function()
		expect(FlagService.effectiveMultiplier(false, true, 3)).toBe(1)
		expect(FlagService.effectiveMultiplier(false, nil, nil)).toBe(1)
	end)

	it("uses the snapshot values once it has loaded", function()
		expect(FlagService.effectiveMultiplier(true, true, 3)).toBe(3)
		expect(FlagService.effectiveMultiplier(true, false, 3)).toBe(1)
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
