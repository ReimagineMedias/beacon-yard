--!strict

-- A seller's mailbox pays each listing once, however many times it is read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ExchangeMail = require(ReplicatedStorage.Shared.ExchangeMail)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("ExchangeMail.collect", function()
	it("pays every entry the profile has not paid yet", function()
		local ids, coins = ExchangeMail.collect({ ["12"] = 250, ["7"] = 100 }, {})
		expect(ids).toEqual({ "12", "7" })
		expect(coins).toBe(350)
	end)

	it("pays nothing for an id the profile already paid", function()
		local ids, coins = ExchangeMail.collect({ ["12"] = 250, ["7"] = 100 }, { "12" })
		expect(ids).toEqual({ "7" })
		expect(coins).toBe(100)
		local again, none = ExchangeMail.collect({ ["12"] = 250 }, { "12" })
		expect(again).toHaveLength(0)
		expect(none).toBe(0)
	end)

	it("skips entries that are not a positive whole number of coins", function()
		local mail: { [string]: unknown } = {
			a = -5,
			b = 0,
			c = 0 / 0,
			d = math.huge,
			e = 1.5,
			f = "100",
			g = true,
			h = 2 ^ 40,
			ok = 20,
		}
		local ids, coins = ExchangeMail.collect(mail, {})
		expect(ids).toEqual({ "ok" })
		expect(coins).toBe(20)
	end)

	it("treats a missing or malformed mailbox as empty", function()
		expect(select(2, ExchangeMail.collect(nil, {}))).toBe(0)
		expect(select(2, ExchangeMail.collect("mail", {}))).toBe(0)
	end)
end)

describe("ExchangeMail.remember", function()
	it("keeps the last LIMIT ids", function()
		local paid: { string } = {}
		for index = 1, ExchangeMail.LIMIT do
			table.insert(paid, "old" .. index)
		end
		ExchangeMail.remember(paid, { "new1", "new2" })
		expect(paid).toHaveLength(ExchangeMail.LIMIT)
		expect(paid[1]).toBe("old3")
		expect(paid[ExchangeMail.LIMIT]).toBe("new2")
	end)
end)

describe("ExchangeMail.without", function()
	it("leaves only the entries still unpaid", function()
		local left = ExchangeMail.without({ ["12"] = 250, ["7"] = 100 }, { "12" })
		expect(left).toEqual({ ["7"] = 100 })
		expect(ExchangeMail.without(nil, { "1" })).toEqual({})
	end)
end)
