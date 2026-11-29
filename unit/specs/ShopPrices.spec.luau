--!strict

-- Every shop price in Config is a positive whole number of coins: a 0 or
-- a fraction from a bad data edit would be a free or broken item. And every
-- coin item in items.json sits inside the band for its kind, so a typo that
-- ships a 4-coin Shield (the incident drill's scenario) fails CI before it
-- can mint coins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Config shop prices", function()
	it("are positive integers", function()
		local checked = 0
		for key, value in (Config :: unknown) :: { [string]: unknown } do
			if string.match(key, "_PRICE$") or string.match(key, "_COST$") then
				checked += 1
				local ok = typeof(value) == "number" and value > 0 and value == math.floor(value)
				expect(if ok then key else key .. " = " .. tostring(value)).toBe(key)
			end
		end
		-- SPEED_PRICE, SHIELD_PRICE and WRENCH_REPAIR_COST at least.
		expect(checked).toBeGreaterThanOrEqual(3)
	end)
end)

-- Coins a coin item of each kind may cost. A rebuild costs nothing by
-- design; Robux items have no coin price.
local BANDS: { [string]: { min: number, max: number } } = {
	upgrade = { min = 15, max = 500 },
	consumable = { min = 20, max = 200 },
	upkeep = { min = 10, max = 100 },
}

describe("items.json coin prices", function()
	it("sit inside the band for their kind", function()
		local checked = 0
		for _, row in Content.files().items do
			if row.currency == "Coins" and row.kind ~= "rebuild" then
				checked += 1
				local band = BANDS[row.kind]
				local price = row.price or -1
				local ok = band ~= nil and price >= band.min and price <= band.max
				expect(if ok then row.id else string.format("%s (%s) costs %s", row.id, row.kind, tostring(row.price))).toBe(
					row.id
				)
			end
		end
		expect(checked).toBeGreaterThanOrEqual(3)
	end)
end)
