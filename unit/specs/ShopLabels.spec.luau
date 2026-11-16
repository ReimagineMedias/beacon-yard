--!strict

-- The words on the shop buttons. They are plain functions from numbers to
-- text, which is why they can be checked without drawing anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ShopLabels = require(ReplicatedStorage.Shared.ShopLabels)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("ShopLabels.item", function()
	it("says how many coins are missing when you cannot afford it", function()
		expect(ShopLabels.item("Speed", 25, 10, "faster for good")).toBe("Speed\n25 coins, need 15 more")
	end)

	it("says what the item does once you can", function()
		expect(ShopLabels.item("Speed", 25, 25, "faster for good")).toBe("Speed\n25 coins, faster for good")
	end)
end)

describe("ShopLabels.wallet", function()
	it("shows the coin count", function()
		expect(ShopLabels.wallet(7)).toBe("You have 7 coins")
	end)
end)

describe("ShopLabels.pack", function()
	it("names the id to set until the product exists", function()
		expect(ShopLabels.pack(false, 50)).toBe("Coin Pack\nset COIN_PACK_PRODUCT_ID")
	end)

	it("shows the coins in the pack once it is on sale", function()
		expect(ShopLabels.pack(true, 50)).toBe("Coin Pack\n50 coins")
	end)
end)

describe("ShopLabels.pass", function()
	it("names the id to set until the pass exists", function()
		expect(ShopLabels.pass(false, false, 4)).toBe("Speed Pass\nset SPEED_PASS_ID")
	end)

	it("says owned once the player has it", function()
		expect(ShopLabels.pass(true, true, 4)).toBe("Speed Pass\nowned")
	end)

	it("shows the bonus while it is for sale", function()
		expect(ShopLabels.pass(true, false, 4)).toBe("Speed Pass\n+4 speed for good, Robux")
	end)
end)
