--!strict

-- The launch dashboard's summary and alerts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LaunchMetrics = require(ReplicatedStorage.Shared.LaunchMetrics)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local function snapshot(server: string, at: number, overrides: { [string]: number }?): LaunchMetrics.Snapshot
	local base = {
		server = server,
		at = at,
		version = 7,
		players = 10,
		peakPlayers = 12,
		joins = 3,
		leaves = 2,
		purchases = 1,
		coinsEarned = 400,
		coinsSpent = 200,
		drills = 4,
		errors = 1,
		fps = 58,
		memoryMb = 1200,
	} :: { [string]: unknown }
	local changes: { [string]: number } = overrides or {}
	for key, value in changes do
		base[key] = value
	end
	return (base :: unknown) :: LaunchMetrics.Snapshot
end

describe("LaunchMetrics", function()
	it("adds fresh servers and counts stale ones apart", function()
		local summary = LaunchMetrics.aggregate({
			snapshot("a", 1000),
			snapshot("b", 990, { players = 6, fps = 40 }),
			snapshot("c", 700),
		}, 1000, 120)
		expect(summary.servers).toBe(2)
		expect(summary.staleServers).toBe(1)
		expect(summary.ccu).toBe(16)
		expect(summary.worstFps).toBe(40)
		expect(summary.meanFps).toBe(49)
		expect(summary.versions["7"]).toBe(2)
	end)

	it("is healthy with no alerts on a good minute", function()
		local summary = LaunchMetrics.aggregate({ snapshot("a", 1000) }, 1000, 120)
		expect(LaunchMetrics.alerts(summary, LaunchMetrics.DEFAULT_THRESHOLDS)).toEqual({})
	end)

	it("raises frame rate, errors, versions and economy alerts", function()
		local summary = LaunchMetrics.aggregate({
			snapshot("a", 1000, { fps = 30, errors = 20, coinsSpent = 50 }),
			snapshot("b", 1000, { version = 8, coinsSpent = 50 }),
		}, 1000, 120)
		local alerts = LaunchMetrics.alerts(summary, LaunchMetrics.DEFAULT_THRESHOLDS)
		expect(alerts[1]).toBe("frame rate: worst server 30 fps, under 45")
		expect(alerts).toContain("errors: 10.5 a minute per server, over 5")
		expect(alerts).toContain("versions: servers run 2 place versions")
		expect(alerts).toContain("economy: 8.0 coins earned per coin spent, over 4")
	end)

	it("says when nobody reports", function()
		local summary = LaunchMetrics.aggregate({}, 1000, 120)
		expect(LaunchMetrics.alerts(summary, LaunchMetrics.DEFAULT_THRESHOLDS)).toEqual({
			"no server has reported in the last window",
		})
	end)

	it("reads only complete snapshots", function()
		expect(LaunchMetrics.read(snapshot("a", 1))).never.toBeNil()
		expect(LaunchMetrics.read({ server = "a" })).toBeNil()
		expect(LaunchMetrics.read("junk")).toBeNil()
	end)
end)
