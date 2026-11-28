--!strict

-- The words on the shop buttons. They are plain functions from numbers to
-- text, which is why they can be checked without drawing anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ShopLabels = require(ReplicatedStorage.Shared.ShopLabels)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("ShopLabels.english", function()
	it("fills each placeholder from the arguments", function()
		local args: ShopLabels.Args = { n = 25 }
		expect(ShopLabels.english("shop.price", args)).toBe("25 coins")
	end)

	it("leaves a placeholder alone when its argument is missing", function()
		expect(ShopLabels.english("shop.price", {})).toBe("{n} coins")
	end)

	it("returns an unknown key as itself, so a typo shows on screen", function()
		expect(ShopLabels.english("shop.nope")).toBe("shop.nope")
	end)
end)

describe("a translate function", function()
	it("is asked for the sentence instead of the English one", function()
		local function shout(key: string, _args: ShopLabels.Args?): string
			return string.upper(key)
		end
		expect(ShopLabels.wallet(7, shout)).toBe("SHOP.WALLET")
	end)

	it("gets the arguments its sentence needs", function()
		local seen: { [string]: string | number } = {}
		local function spy(_key: string, args: ShopLabels.Args?): string
			if args ~= nil then
				for name, value in args do
					seen[name] = value
				end
			end
			return ""
		end
		ShopLabels.wallet(7, spy)
		expect(seen.n).toBe(7)
	end)
end)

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

	it("shows the coins in the pack once it is on sale, with Robux until the price is known", function()
		expect(ShopLabels.pack(true, 50)).toBe("Coin Pack\n50 coins, Robux")
	end)

	it("shows the live Robux price when it is known", function()
		expect(ShopLabels.pack(true, 50, nil, 99)).toBe("Coin Pack\n50 coins, 99 Robux")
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

	it("shows the live Robux price when it is known", function()
		expect(ShopLabels.pass(true, false, 4, nil, 199)).toBe("Speed Pass\n+4 speed for good, 199 Robux")
	end)
end)
