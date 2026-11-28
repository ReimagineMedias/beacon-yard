--!strict

-- The contextual offer rules: when a near-miss offer is fair, which
-- product it is, and that the banner copy stays calm and names the price.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

-- A player who has played a few drills, has 12 coins, no Shield and has
-- seen no offer yet, checked right after a drill.
local function base(): OfferRules.OfferState
	return {
		phase = "Cooldown",
		coins = 12,
		shieldCharges = 0,
		drillsPlayed = 5,
		offersThisSession = 0,
		lastOfferAt = nil,
		lastPurchaseAt = nil,
		now = 5000,
	}
end

local DOWNED: OfferRules.DrillResult = { downed = true, endHealth = 0 }
local CLOSE: OfferRules.DrillResult = { downed = false, endHealth = 15 }
local SAFE: OfferRules.DrillResult = { downed = false, endHealth = 70 }

-- A pressure word as a whole word ("now" but not "know" or "snow"), any
-- case. "!" is not a letter, so it matches anywhere.
local function hasPressure(text: string): string?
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

describe("pressure word matching", function()
	it("matches whole words only", function()
		expect(hasPressure("Buy it now")).toBe("now")
		expect(hasPressure("Last chance to buy")).toBe("last chance")
		expect(hasPressure("know")).toBeNil()
		expect(hasPressure("snow")).toBeNil()
		expect(hasPressure("Wow!")).toBe("!")
	end)
end)

describe("OfferRules.nearMiss", function()
	it("counts a downed player", function()
		expect(OfferRules.nearMiss(DOWNED)).toBe(true)
	end)

	it("counts survival one drone hit from down", function()
		expect(OfferRules.nearMiss(CLOSE)).toBe(true)
	end)

	it("does not count a comfortable win", function()
		expect(OfferRules.nearMiss(SAFE)).toBe(false)
	end)

	it("needs endHealth above 0 to count a close survival", function()
		expect(OfferRules.nearMiss({ downed = false, endHealth = 0 })).toBe(false)
	end)
end)

describe("OfferRules.decide", function()
	it("never offers mid drill", function()
		local state = base()
		state.phase = "Active"
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("in-drill")
	end)

	it("only offers in Cooldown", function()
		local state = base()
		state.phase = "Idle"
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("not-cooldown")
	end)

	it("does not offer after an easy drill", function()
		local kind, why = OfferRules.decide(base(), SAFE)
		expect(kind).toBe("none")
		expect(why).toBe("no-near-miss")
	end)

	it("stops at the session cap", function()
		local state = base()
		state.offersThisSession = 2
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("session-cap")
	end)

	it("waits out the cooldown after an offer", function()
		local state = base()
		state.lastOfferAt = 4700
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("cooldown")
	end)

	it("waits out the cooldown after a purchase", function()
		local state = base()
		state.lastPurchaseAt = 4900
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("just-bought")
	end)

	it("skips a player who already holds a Shield", function()
		local state = base()
		state.shieldCharges = 1
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("shielded")
	end)

	it("offers the Shield for coins first", function()
		local state = base()
		state.coins = 40
		local kind, why = OfferRules.decide(state, CLOSE)
		expect(kind).toBe("shield")
		expect(why).toBe("ok")
	end)

	it("offers no Robux to newcomers", function()
		local state = base()
		state.drillsPlayed = 2
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("none")
		expect(why).toBe("too-new")
	end)

	it("offers the Coin Pack last", function()
		local kind, why = OfferRules.decide(base(), DOWNED)
		expect(kind).toBe("coin-pack")
		expect(why).toBe("ok")
	end)

	it("offers again once the cooldowns expire", function()
		local state = base()
		state.lastOfferAt = 4400
		state.lastPurchaseAt = 4400
		state.offersThisSession = 1
		local kind, why = OfferRules.decide(state, DOWNED)
		expect(kind).toBe("coin-pack")
		expect(why).toBe("ok")
	end)
end)

describe("OfferRules.copy", function()
	it("is empty for no offer", function()
		expect(OfferRules.copy("none", 0)).toBe("")
	end)

	it("names the price, fits the banner and stays calm", function()
		local cases: { { kind: string, price: number } } = {
			{ kind = "shield", price = 40 },
			{ kind = "coin-pack", price = 99 },
		}
		for _, case in cases do
			local text = OfferRules.copy(case.kind, case.price)
			expect(string.find(text, tostring(case.price), 1, true)).never.toBeNil()
			expect(#text).toBeGreaterThan(0)
			expect(#text).toBeLessThanOrEqual(OfferRules.MAX_COPY_LENGTH)
			expect(hasPressure(text)).toBeNil()
		end
	end)
end)
