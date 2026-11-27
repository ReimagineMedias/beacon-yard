--!strict

-- The strike ledger is the stored, shared record of a player's strikes.
-- These specs cover reading a stored value, adding a strike, merging the
-- records of two servers, and the message that carries one strike.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ExploitWatch = require(ServerStorage.Server.ExploitWatch)
local StrikeLedger = require(ServerStorage.Server.StrikeLedger)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

-- A strike with the id it would get if it had been stored before ids
-- (unless the test names one).
local function strike(kind: ExploitWatch.Kind, at: number, server: string, id: string?): StrikeLedger.Strike
	return { id = id or StrikeLedger.legacyId(kind, at, server), kind = kind, at = at, server = server }
end

describe("StrikeLedger.empty", function()
	it("has no strikes and no bans", function()
		expect(StrikeLedger.empty()).toEqual({ strikes = {}, bans = 0 })
	end)
end)

describe("StrikeLedger.read", function()
	it("turns anything that is not a table into empty", function()
		expect(StrikeLedger.read(nil)).toEqual(StrikeLedger.empty())
		expect(StrikeLedger.read("x")).toEqual(StrikeLedger.empty())
		expect(StrikeLedger.read(5)).toEqual(StrikeLedger.empty())
	end)

	it("turns a table with no usable fields into empty", function()
		expect(StrikeLedger.read({})).toEqual(StrikeLedger.empty())
		expect(StrikeLedger.read({ strikes = "no", bans = "no" })).toEqual(StrikeLedger.empty())
	end)

	it("keeps good strikes and the ban count", function()
		local raw: { [string]: unknown } = {
			strikes = { { id = "g1", kind = "speed", at = 5, server = "s1" } },
			bans = 2,
		}
		local record = StrikeLedger.read(raw)
		expect(record).toEqual({ strikes = { strike("speed", 5, "s1", "g1") }, bans = 2 })
	end)

	it("gives a strike stored without an id its legacy id", function()
		local record = StrikeLedger.read({ strikes = { { kind = "speed", at = 5, server = "s1" } } })
		expect(record.strikes[1].id).toBe("speed|5|s1")
	end)

	it("drops bad strikes", function()
		local raw: { [string]: { unknown } } = {
			strikes = {
				{ kind = "speed", at = 5, server = "s1" },
				"junk",
				{ kind = "speed", at = "5", server = "s1" },
				{ kind = "speed", at = 0 / 0, server = "s1" },
				{ kind = "speed", at = 5 },
				{ kind = 7, at = 5, server = "s1" },
			},
		}
		local record = StrikeLedger.read(raw)
		expect(record.strikes).toHaveLength(1)
	end)

	it("drops unknown kinds", function()
		local raw: { [string]: { unknown } } = {
			strikes = {
				{ kind = "fly", at = 5, server = "s1" },
				{ kind = "honeypot", at = 6, server = "s1" },
			},
		}
		local record = StrikeLedger.read(raw)
		expect(record.strikes).toHaveLength(1)
		expect(record.strikes[1].kind).toBe("honeypot")
	end)

	it("accepts bans only as a non-negative integer", function()
		expect(StrikeLedger.read({ bans = 0 }).bans).toBe(0)
		expect(StrikeLedger.read({ bans = 3 }).bans).toBe(3)
		expect(StrikeLedger.read({ bans = -1 }).bans).toBe(0)
		expect(StrikeLedger.read({ bans = 1.5 }).bans).toBe(0)
		expect(StrikeLedger.read({ bans = math.huge }).bans).toBe(0)
		expect(StrikeLedger.read({ bans = "2" }).bans).toBe(0)
	end)
end)

describe("StrikeLedger.add", function()
	it("returns a new record and leaves the old one alone", function()
		local old = StrikeLedger.empty()
		local new = StrikeLedger.add(old, strike("speed", 1, "s1"))
		expect(old.strikes).toHaveLength(0)
		expect(new.strikes).toHaveLength(1)
		expect(new).never.toBe(old)
	end)

	it("keeps the ban count", function()
		local old = { strikes = {}, bans = 3 }
		expect(StrikeLedger.add(old, strike("speed", 1, "s1")).bans).toBe(3)
	end)

	it("keeps only the newest MAX_STRIKES", function()
		local record = StrikeLedger.empty()
		for i = 1, StrikeLedger.MAX_STRIKES + 5 do
			record = StrikeLedger.add(record, strike("speed", i, "s1"))
		end
		expect(record.strikes).toHaveLength(StrikeLedger.MAX_STRIKES)
		expect(record.strikes[1].at).toBe(6)
	end)
end)

describe("StrikeLedger.merge", function()
	local A: StrikeLedger.Record = {
		strikes = { strike("speed", 100, "s1"), strike("teleport", 200, "s1") },
		bans = 1,
	}
	local B: StrikeLedger.Record = {
		strikes = { strike("teleport", 200, "s1"), strike("honeypot", 150, "s2"), strike("speed", 100, "s2") },
		bans = 2,
	}

	it("unions strikes and removes duplicates by id", function()
		local merged = StrikeLedger.merge(A, B, 300, 600)
		expect(merged.strikes).toHaveLength(4)
	end)

	it("keeps two strikes of one kind in the same second", function()
		local x: StrikeLedger.Record = { strikes = { strike("speed", 100, "s1", "g1") }, bans = 0 }
		local y: StrikeLedger.Record = { strikes = { strike("speed", 100, "s1", "g2") }, bans = 0 }
		expect(StrikeLedger.merge(x, y, 300, 600).strikes).toHaveLength(2)
		expect(StrikeLedger.merge(x, y, 300, 600)).toEqual(StrikeLedger.merge(y, x, 300, 600))
	end)

	it("keeps a strike repeated under one id only once", function()
		local x: StrikeLedger.Record = {
			strikes = { strike("speed", 100, "s1", "g1"), strike("speed", 100, "s1", "g1") },
			bans = 0,
		}
		expect(StrikeLedger.merge(x, StrikeLedger.empty(), 300, 600).strikes).toHaveLength(1)
	end)

	it("keeps strikes that differ only by server", function()
		local merged = StrikeLedger.merge(A, B, 300, 600)
		local servers = {}
		for _, s in merged.strikes do
			if s.kind == "speed" then
				table.insert(servers, s.server)
			end
		end
		table.sort(servers)
		expect(servers).toEqual({ "s1", "s2" })
	end)

	it("sorts strikes by time ascending", function()
		local merged = StrikeLedger.merge(A, B, 300, 600)
		local times = {}
		for _, s in merged.strikes do
			table.insert(times, s.at)
		end
		expect(times).toEqual({ 100, 100, 150, 200 })
	end)

	it("drops strikes older than the window", function()
		local merged = StrikeLedger.merge(A, B, 750, 600)
		-- oldest kept is 150; the two at 100 are gone
		expect(merged.strikes).toHaveLength(2)
		expect(merged.strikes[1].at).toBe(150)
	end)

	it("keeps a strike exactly at the edge of the window", function()
		local merged = StrikeLedger.merge(A, B, 700, 600)
		expect(merged.strikes).toHaveLength(4)
	end)

	it("takes the larger ban count", function()
		expect(StrikeLedger.merge(A, B, 300, 600).bans).toBe(2)
		expect(StrikeLedger.merge(B, A, 300, 600).bans).toBe(2)
	end)

	it("keeps the newest MAX_STRIKES", function()
		local many = StrikeLedger.empty()
		for i = 1, StrikeLedger.MAX_STRIKES + 10 do
			many.strikes[i] = strike("speed", i, "s1")
		end
		local merged = StrikeLedger.merge(many, StrikeLedger.empty(), 1000, 1000)
		expect(merged.strikes).toHaveLength(StrikeLedger.MAX_STRIKES)
		expect(merged.strikes[1].at).toBe(11)
	end)

	it("is commutative", function()
		expect(StrikeLedger.merge(A, B, 300, 600)).toEqual(StrikeLedger.merge(B, A, 300, 600))
	end)

	it("is commutative when strikes share a time", function()
		local x: StrikeLedger.Record = { strikes = { strike("speed", 1, "b"), strike("teleport", 1, "a") }, bans = 0 }
		local y: StrikeLedger.Record = { strikes = { strike("speed", 1, "a") }, bans = 0 }
		expect(StrikeLedger.merge(x, y, 10, 100)).toEqual(StrikeLedger.merge(y, x, 10, 100))
	end)

	it("is idempotent", function()
		local once = StrikeLedger.merge(A, B, 300, 600)
		expect(StrikeLedger.merge(once, once, 300, 600)).toEqual(once)
		expect(StrikeLedger.merge(once, B, 300, 600)).toEqual(once)
	end)

	it("does not change its inputs", function()
		StrikeLedger.merge(A, B, 300, 600)
		expect(A.strikes).toHaveLength(2)
		expect(B.strikes).toHaveLength(3)
	end)
end)

describe("StrikeLedger messages", function()
	it("encodes a strike with short keys", function()
		expect(StrikeLedger.encodeMessage(42, strike("teleport", 9, "s1", "g1"))).toEqual({
			u = 42,
			i = "g1",
			k = "teleport",
			t = 9,
			s = "s1",
		})
	end)

	it("decodes what it encoded", function()
		local userId, decoded =
			StrikeLedger.decodeMessage(StrikeLedger.encodeMessage(42, strike("teleport", 9, "s1", "g1")))
		expect(userId).toBe(42)
		expect(decoded).toEqual(strike("teleport", 9, "s1", "g1"))
	end)

	it("gives a message without an id the legacy id", function()
		local _, decoded = StrikeLedger.decodeMessage({ u = 42, k = "teleport", t = 9, s = "s1" })
		expect(decoded).toEqual(strike("teleport", 9, "s1"))
	end)

	it("returns nils for anything malformed", function()
		local bad: { unknown } = {
			"x",
			{},
			{ u = "1", k = "speed", t = 1, s = "s" },
			{ u = 1, k = "fly", t = 1, s = "s" },
			{ u = 1, k = "speed", t = "1", s = "s" },
			{ u = 1, k = "speed", t = 1 },
			{ u = 0 / 0, k = "speed", t = 1, s = "s" },
		}
		for _, raw in bad do
			local userId, decoded = StrikeLedger.decodeMessage(raw)
			expect(userId).toBeNil()
			expect(decoded).toBeNil()
		end
		local userId, decoded = StrikeLedger.decodeMessage(nil)
		expect(userId).toBeNil()
		expect(decoded).toBeNil()
	end)
end)
