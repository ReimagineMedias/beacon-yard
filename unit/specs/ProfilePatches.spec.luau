--!strict

-- Profile patches: a stored repair applies once, in order, and never
-- takes a balance below 0 or bought coins before earned ones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ProfilePatches = require(ServerStorage.Server.ProfilePatches)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function data(coins: number, bought: number): ProfilePatches.PatchData
	return { coins = coins, boughtCoins = bought, appliedPatchIds = {} }
end

local function patch(id: string, coins: number): ProfilePatches.Patch
	return { id = id, coins = coins, reason = "test" }
end

describe("ProfilePatches.read", function()
	it("accepts a patch", function()
		expect(ProfilePatches.read({ id = "a", coins = -36, reason = "Shield sold at 4 coins" })).toEqual({
			id = "a",
			coins = -36,
			reason = "Shield sold at 4 coins",
		})
	end)

	it("refuses anything that is not a whole-number patch with short text", function()
		expect(ProfilePatches.read(nil)).toBeNil()
		expect(ProfilePatches.read("a")).toBeNil()
		expect(ProfilePatches.read({ id = "a", coins = 1 })).toBeNil()
		expect(ProfilePatches.read({ id = "", coins = 1, reason = "x" })).toBeNil()
		expect(ProfilePatches.read({ id = "a", coins = 1.5, reason = "x" })).toBeNil()
		expect(ProfilePatches.read({ id = "a", coins = math.huge, reason = "x" })).toBeNil()
		expect(ProfilePatches.read({ id = "a", coins = 0 / 0, reason = "x" })).toBeNil()
		expect(ProfilePatches.read({ id = "a", coins = "5", reason = "x" })).toBeNil()
		expect(ProfilePatches.read({ id = string.rep("a", 61), coins = 1, reason = "x" })).toBeNil()
	end)
end)

describe("ProfilePatches.pending", function()
	it("keeps stored order and skips applied ids", function()
		local list = { patch("a", 1), patch("b", 2), patch("c", 3) }
		local ids = {}
		for _, p in ProfilePatches.pending(list, { "b" }) do
			table.insert(ids, p.id)
		end
		expect(ids).toEqual({ "a", "c" })
	end)

	it("counts a repeated id once and drops junk", function()
		local list: { unknown } = { patch("a", 1), patch("a", 5), "junk", { id = "x" } }
		expect(#ProfilePatches.pending(list, {})).toBe(1)
		expect(ProfilePatches.pending(list, {})[1].coins).toBe(1)
	end)

	it("is empty when everything was applied", function()
		expect(ProfilePatches.pending({ patch("a", 1) }, { "a" })).toEqual({})
	end)
end)

describe("ProfilePatches.apply", function()
	it("adds coins and records the id", function()
		local profile = data(10, 0)
		expect(ProfilePatches.apply(profile, patch("a", 25))).toBe(true)
		expect(profile.coins).toBe(35)
		expect(profile.appliedPatchIds).toEqual({ "a" })
	end)

	it("is idempotent: the same id changes nothing the second time", function()
		local profile = data(10, 0)
		ProfilePatches.apply(profile, patch("a", -4))
		expect(ProfilePatches.apply(profile, patch("a", -4))).toBe(false)
		expect(profile.coins).toBe(6)
		expect(#profile.appliedPatchIds).toBe(1)
	end)

	it("never takes a balance below 0", function()
		local profile = data(10, 0)
		ProfilePatches.apply(profile, patch("a", -36))
		expect(profile.coins).toBe(0)
	end)

	it("takes earned coins before bought ones", function()
		local profile = data(50, 30)
		ProfilePatches.apply(profile, patch("a", -20))
		expect(profile.coins).toBe(30)
		expect(profile.boughtCoins).toBe(30)
		ProfilePatches.apply(profile, patch("b", -10))
		expect(profile.coins).toBe(20)
		expect(profile.boughtCoins).toBe(20)
	end)

	it("keeps the newest 50 ids", function()
		local profile = data(0, 0)
		for index = 1, 52 do
			ProfilePatches.apply(profile, patch("p" .. index, 1))
		end
		expect(#profile.appliedPatchIds).toBe(ProfilePatches.APPLIED_LIMIT)
		expect(profile.appliedPatchIds[1]).toBe("p3")
		expect(profile.appliedPatchIds[50]).toBe("p52")
		expect(profile.coins).toBe(52)
	end)
end)
