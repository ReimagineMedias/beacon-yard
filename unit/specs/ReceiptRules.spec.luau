--!strict

-- The receipt rules of m14: the purchase id is saved with the coins, so a
-- receipt that Roblox delivers again grants nothing. Pure tables, no
-- DataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local DataMigration = require(ServerStorage.Server.DataMigration)
local ReceiptRules = require(ServerStorage.Server.ReceiptRules)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local PRODUCT = 4242

local function receipt(purchaseId: string): ReceiptRules.ReceiptInfo
	return { PurchaseId = purchaseId, PlayerId = 7, ProductId = PRODUCT }
end

describe("ReceiptRules.applyReceipt", function()
	it("adds the coins and records the id in the same call", function()
		local data = DataMigration.template()
		local applied = ReceiptRules.applyReceipt(data, receipt("p-1"), 50)
		expect(applied).never.toBeNil()
		expect(data.coins).toBe(50)
		expect(ReceiptRules.hasPurchase(data, "p-1")).toBe(true)
		expect(#data.recentPurchaseIds).toBe(1)
	end)

	it("grants nothing for an id that is already recorded", function()
		local data = DataMigration.template()
		ReceiptRules.applyReceipt(data, receipt("p-1"), 50)
		local again = ReceiptRules.applyReceipt(data, receipt("p-1"), 50)
		expect(again).toBeNil()
		expect(data.coins).toBe(50)
		expect(#data.recentPurchaseIds).toBe(1)
	end)

	it("pays a different id again", function()
		local data = DataMigration.template()
		ReceiptRules.applyReceipt(data, receipt("p-1"), 50)
		ReceiptRules.applyReceipt(data, receipt("p-2"), 50)
		expect(data.coins).toBe(100)
		expect(data.recentPurchaseIds).toEqual({ "p-1", "p-2" })
	end)

	it("keeps only the last RECENT_LIMIT ids, dropping the oldest", function()
		local data = DataMigration.template()
		for index = 1, ReceiptRules.RECENT_LIMIT + 3 do
			ReceiptRules.applyReceipt(data, receipt("p-" .. tostring(index)), 1)
		end
		expect(#data.recentPurchaseIds).toBe(ReceiptRules.RECENT_LIMIT)
		expect(ReceiptRules.hasPurchase(data, "p-1")).toBe(false)
		expect(ReceiptRules.hasPurchase(data, "p-3")).toBe(false)
		expect(ReceiptRules.hasPurchase(data, "p-4")).toBe(true)
		expect(ReceiptRules.hasPurchase(data, "p-" .. tostring(ReceiptRules.RECENT_LIMIT + 3))).toBe(true)
		expect(data.coins).toBe(ReceiptRules.RECENT_LIMIT + 3)
	end)
end)

describe("ReceiptRules.undoReceipt", function()
	it("takes back the coins and the id after a failed save", function()
		local data = DataMigration.template()
		data.coins = 10
		local applied = ReceiptRules.applyReceipt(data, receipt("p-1"), 50)
		expect(applied).never.toBeNil()
		if applied == nil then
			return
		end
		ReceiptRules.undoReceipt(data, receipt("p-1"), 50, applied)
		expect(data.coins).toBe(10)
		expect(ReceiptRules.hasPurchase(data, "p-1")).toBe(false)
		-- A retry pays cleanly.
		expect(ReceiptRules.applyReceipt(data, receipt("p-1"), 50)).never.toBeNil()
		expect(data.coins).toBe(60)
	end)

	it("puts back the id the full list pushed out", function()
		local data = DataMigration.template()
		for index = 1, ReceiptRules.RECENT_LIMIT do
			ReceiptRules.applyReceipt(data, receipt("p-" .. tostring(index)), 0)
		end
		local applied = ReceiptRules.applyReceipt(data, receipt("late"), 50)
		expect(applied).never.toBeNil()
		if applied == nil then
			return
		end
		expect(applied.evicted).toBe("p-1")
		ReceiptRules.undoReceipt(data, receipt("late"), 50, applied)
		expect(#data.recentPurchaseIds).toBe(ReceiptRules.RECENT_LIMIT)
		expect(data.recentPurchaseIds[1]).toBe("p-1")
		expect(ReceiptRules.hasPurchase(data, "late")).toBe(false)
		expect(data.coins).toBe(0)
	end)

	it("keeps coins the player spent while the save was waiting", function()
		local data = DataMigration.template()
		data.coins = 100
		local applied = ReceiptRules.applyReceipt(data, receipt("p-1"), 50)
		if applied == nil then
			error("first grant was refused")
		end
		data.coins -= 25
		ReceiptRules.undoReceipt(data, receipt("p-1"), 50, applied)
		expect(data.coins).toBe(75)
	end)
end)

describe("a profile saved before recentPurchaseIds existed", function()
	it("starts with an empty list in the template", function()
		local template = DataMigration.template()
		expect(template.recentPurchaseIds).toEqual({})
		-- Every call returns a fresh list, so two profiles never share one.
		expect(DataMigration.template().recentPurchaseIds).never.toBe(template.recentPurchaseIds)
	end)
end)
