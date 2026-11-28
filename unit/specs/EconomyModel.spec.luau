--!strict

-- The economy in the data folder keeps every player type inside its bands for
-- 30 days, with and without the Scrap Rush multiplier. Change a price or a
-- reward and this spec says whether the economy still holds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local EconomyModel = require(ReplicatedStorage.Shared.EconomyModel)
local Content = require(ReplicatedStorage.Shared.Content)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function failures(multiplier: number): { string }
	local bad = {}
	for _, verdict in EconomyModel.verdicts(EconomyModel.DAYS, multiplier) do
		if not verdict.ok then
			table.insert(bad, verdict.archetype .. ": " .. verdict.reason)
		end
	end
	return bad
end

describe("EconomyModel", function()
	it("keeps every player type in its bands for 30 days", function()
		expect(failures(1)).toEqual({})
	end)

	it("still holds during a double-coin event", function()
		expect(failures(2)).toEqual({})
	end)

	it("prices tiers from the curve, rising every tier", function()
		local wrench = Content.upgrade("Wrench")
		local last = 0
		for tier = 1, wrench.maxTier do
			local cost = EconomyModel.upgradeCost(wrench, tier)
			expect(cost).toBeGreaterThan(last)
			last = cost
		end
	end)

	it("lists Speed first, then one pass of the tracks per rebuild", function()
		local purchases = EconomyModel.purchases(1)
		expect(purchases[1]).toBe(Content.price("Speed"))
		expect(#purchases).toBe(1 + 2 * #EconomyModel.trackCosts())
	end)
end)
