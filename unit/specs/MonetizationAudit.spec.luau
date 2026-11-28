--!strict

-- The store copy passes the monetization audit (design/monetization-audit.md):
-- no pressure words, short offer lines, and offers only at the moments
-- OfferRules allows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local ShopLabels = require(ReplicatedStorage.Shared.ShopLabels)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

-- A pressure word as a whole word ("now" but not "know" or "snow"), any
-- case. "!" is not a letter, so it matches anywhere.
local function pressureIn(text: string): string?
	local lower = string.lower(text)
	for _, word in OfferRules.PRESSURE_WORDS do
		local lowerWord = string.lower(word)
		local found = if string.find(lowerWord, "%a") == nil
			then string.find(lower, lowerWord, 1, true)
			else string.find(lower, "%f[%w]" .. lowerWord .. "%f[%W]")
		if found then
			return word
		end
	end
	return nil
end

describe("monetization audit", function()
	it("reads pressure words as whole words", function()
		expect(pressureIn("Get it now")).toBe("now")
		expect(pressureIn("know")).toBeNil()
		expect(pressureIn("snow")).toBeNil()
	end)

	it("keeps pressure words out of every shop label", function()
		for key, text in ShopLabels.source() do
			local found = pressureIn(text)
			expect(found == nil and key or key .. ": " .. tostring(found)).toBe(key)
		end
	end)

	it("keeps offer copy short and calm", function()
		for _, line in { OfferRules.copy("shield", OfferRules.SHIELD_PRICE), OfferRules.copy("coin-pack", 99) } do
			expect(#line).toBeLessThanOrEqual(OfferRules.MAX_COPY_LENGTH)
			expect(pressureIn(line)).toBeNil()
		end
	end)

	it("never offers during a drill or past the session cap", function()
		local result = { downed = true, endHealth = 0 }
		local state = {
			phase = "Active",
			coins = 100,
			shieldCharges = 0,
			drillsPlayed = 9,
			offersThisSession = 0,
			now = 1000,
		}
		expect((OfferRules.decide(state, result))).toBe("none")
		state.phase = "Cooldown"
		state.offersThisSession = OfferRules.MAX_PER_SESSION
		expect((OfferRules.decide(state, result))).toBe("none")
	end)

	it("offers coins before Robux, and Robux only to players with a few drills", function()
		local result = { downed = false, endHealth = 5 }
		local state = {
			phase = "Cooldown",
			coins = 100,
			shieldCharges = 0,
			drillsPlayed = 0,
			offersThisSession = 0,
			now = 1000,
		}
		expect((OfferRules.decide(state, result))).toBe("shield")
		state.coins = 0
		expect((OfferRules.decide(state, result))).toBe("none")
		state.drillsPlayed = OfferRules.MIN_DRILLS_FOR_ROBUX
		expect((OfferRules.decide(state, result))).toBe("coin-pack")
	end)
end)
