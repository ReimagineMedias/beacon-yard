--!strict

-- Relevance decides which players receive a drone's snapshots. These
-- specs are the big worlds challenge checks: zones that touch (undirected),
-- flat distance, enter and leave ranges, and that the current set is
-- never changed. One also runs the game's own zone links.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Relevance = require(ReplicatedStorage.Shared.Relevance)
local ZoneLayout = require(ReplicatedStorage.Shared.ZoneLayout)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

-- WestApron and NorthVault both join CentralYard, but not each other.
local links: { Relevance.ZoneLink } = {
	{ a = "WestApron", b = "CentralYard", width = 12 },
	{ a = "CentralYard", b = "NorthVault", width = 10 },
}

local drone: Relevance.Entity = { position = Vector3.new(0, 4, 0), zone = "CentralYard" }
local viewers: { Relevance.Viewer } = {
	{ id = 1, position = Vector3.new(30, 3, 0), zone = "CentralYard" }, -- 30 studs, same zone
	{ id = 2, position = Vector3.new(-100, 3, 0), zone = "WestApron" }, -- 100, linked zone
	{ id = 3, position = Vector3.new(0, 3, 130), zone = "NorthVault" }, -- 130, linked, between ranges
	{ id = 4, position = Vector3.new(0, 3, 150), zone = "NorthVault" }, -- 150, beyond leave range
	{ id = 5, position = Vector3.new(10, 103, 0), zone = "CentralYard" }, -- 10 flat, 100 up
}

local function ids(set: { [number]: boolean }): { number }
	local list = {}
	for id, on in set do
		if on then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

describe("Relevance ranges", function()
	it("uses 120 to enter and 140 to leave", function()
		expect(Relevance.ENTER_RANGE).toBe(120)
		expect(Relevance.LEAVE_RANGE).toBe(140)
	end)
end)

describe("Relevance.zonesTouch", function()
	it("touches its own zone", function()
		expect(Relevance.zonesTouch(links, "CentralYard", "CentralYard")).toBe(true)
	end)

	it("follows a link", function()
		expect(Relevance.zonesTouch(links, "WestApron", "CentralYard")).toBe(true)
	end)

	it("treats links as undirected", function()
		expect(Relevance.zonesTouch(links, "CentralYard", "WestApron")).toBe(true)
	end)

	it("does not touch two zones with no link between them", function()
		expect(Relevance.zonesTouch(links, "WestApron", "NorthVault")).toBe(false)
	end)

	it("joins all three blockout zones with the game's links", function()
		expect(Relevance.zonesTouch(ZoneLayout.links, "WestApron", "CentralYard")).toBe(true)
		expect(Relevance.zonesTouch(ZoneLayout.links, "CentralYard", "NorthVault")).toBe(true)
		expect(Relevance.zonesTouch(ZoneLayout.links, "NorthVault", "WestApron")).toBe(true)
	end)
end)

describe("Relevance.recipients", function()
	it("starts players within ENTER_RANGE in a touching zone", function()
		expect(ids(Relevance.recipients(drone, viewers, links, {}))).toEqual({ 1, 2, 5 })
	end)

	it("ignores height", function()
		expect(Relevance.recipients(drone, viewers, links, {})[5]).toBe(true)
	end)

	it("does not start a player between the two ranges", function()
		expect(Relevance.recipients(drone, viewers, links, {})[3]).toBeNil()
	end)

	it("keeps a receiving player within LEAVE_RANGE", function()
		local kept = Relevance.recipients(drone, viewers, links, { [1] = true, [3] = true, [4] = true })
		expect(kept[3]).toBe(true)
	end)

	it("drops a player beyond LEAVE_RANGE", function()
		local kept = Relevance.recipients(drone, viewers, links, { [1] = true, [3] = true, [4] = true })
		expect(kept[4]).toBeNil()
	end)

	it("does not change the current set", function()
		local current = { [2] = true }
		Relevance.recipients(drone, viewers, links, current)
		expect(current[2]).toBe(true)
		expect(current[1]).toBeNil()
	end)

	it("blocks a close player in an unlinked zone", function()
		local westDrone: Relevance.Entity = { position = Vector3.new(-60, 4, 60), zone = "WestApron" }
		local vault: { Relevance.Viewer } = {
			{ id = 7, position = Vector3.new(-50, 3, 70), zone = "NorthVault" },
			{ id = 8, position = Vector3.new(-40, 3, 40), zone = "CentralYard" },
		}
		local zoned = Relevance.recipients(westDrone, vault, links, { [7] = true })
		expect(zoned[7]).toBeNil()
		expect(zoned[8]).toBe(true)
	end)

	it("is empty with no viewers", function()
		expect(next(Relevance.recipients(drone, {}, links, {}))).toBeNil()
	end)
end)
