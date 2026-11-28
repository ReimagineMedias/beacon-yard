--!strict

-- Coins bought with Robux survive a Rebuild, and spending uses earned
-- coins first. The pure split is what DataService and UpgradeService use.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local CoinSplit = require(ReplicatedStorage.Shared.CoinSplit)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("CoinSplit.spend", function()
	it("spends earned coins first and leaves the bought coins alone", function()
		local coins, bought = CoinSplit.spend(150, 50, 80)
		expect(coins).toBe(70)
		expect(bought).toBe(50)
	end)

	it("dips into bought coins only for the part earned coins cannot cover", function()
		local coins, bought = CoinSplit.spend(150, 50, 120)
		expect(coins).toBe(30)
		expect(bought).toBe(30)
	end)

	it("can spend everything", function()
		local coins, bought = CoinSplit.spend(50, 50, 50)
		expect(coins).toBe(0)
		expect(bought).toBe(0)
	end)

	it("refuses more than the balance and amounts that are not positive", function()
		expect(CoinSplit.spend(10, 0, 11)).toBeNil()
		expect(CoinSplit.spend(10, 0, 0)).toBeNil()
		expect(CoinSplit.spend(10, 0, -5)).toBeNil()
	end)

	it("fixes a bought amount above the balance", function()
		local coins, bought = CoinSplit.spend(40, 90, 10)
		expect(coins).toBe(30)
		expect(bought).toBe(30)
	end)
end)

describe("CoinSplit.rebuild", function()
	it("resets earned coins and keeps the bought coins", function()
		local coins, bought = CoinSplit.rebuild(500, 50)
		expect(coins).toBe(50)
		expect(bought).toBe(50)
	end)

	it("leaves nothing for a player who bought nothing", function()
		local coins, bought = CoinSplit.rebuild(500, 0)
		expect(coins).toBe(0)
		expect(bought).toBe(0)
	end)

	it("never keeps more than the balance", function()
		local coins, bought = CoinSplit.rebuild(20, 50)
		expect(coins).toBe(20)
		expect(bought).toBe(20)
	end)
end)

describe("CoinSplit.earned", function()
	it("is the balance minus the bought part", function()
		expect(CoinSplit.earned(150, 50)).toBe(100)
		expect(CoinSplit.earned(10, 50)).toBe(0)
	end)
end)

describe("CoinSplit.clamp", function()
	it("keeps bought between 0 and coins", function()
		expect(CoinSplit.clamp(10, -3)).toBe(0)
		expect(CoinSplit.clamp(10, 4)).toBe(4)
		expect(CoinSplit.clamp(10, 40)).toBe(10)
	end)
end)
