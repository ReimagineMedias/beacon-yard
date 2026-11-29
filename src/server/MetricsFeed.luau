--!strict

-- The launch-day data feed (m17). Each server counts one minute at a time:
-- joins and leaves, coin purchases, coins in and out, drills started,
-- script errors, the mean frame rate and its memory, then writes that
-- minute as a LaunchMetrics.Snapshot to a MemoryStore sorted map
-- (Config.METRICS_MAP), keyed by server and kept for
-- Config.METRICS_TTL_SECONDS. A server that crashes simply stops
-- appearing. `lune run scripts/lune/launch-dashboard` reads the map
-- through Open Cloud and prints the summary and its alerts; the same
-- snapshot sits on the Server script's MetricsSnapshot attribute in Studio.
--
-- AnalyticsService already keeps the long view (retention, revenue, the
-- funnel); this feed is for the first hours, when you need every server's
-- health within a minute. metrics_enabled = false in Experience Configs
-- stops the writes. Failures print [Metrics], never warn.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local Stats = game:GetService("Stats")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LaunchMetrics = require(Shared:WaitForChild("LaunchMetrics"))

local FlagService = require(script.Parent.FlagService)
local GameEvents = require(script.Parent.GameEvents)

export type Counter = "joins" | "leaves" | "purchases" | "coinsEarned" | "coinsSpent" | "drills" | "errors"

local MetricsFeed = {}
MetricsFeed.deps = {}

local counts: { [string]: number } = {}
local frames = 0
local frameSeconds = 0
local peak = 0
local started = false
local failedOnce = false

local function reset()
	counts = { joins = 0, leaves = 0, purchases = 0, coinsEarned = 0, coinsSpent = 0, drills = 0, errors = 0 }
	frames = 0
	frameSeconds = 0
	peak = #Players:GetPlayers()
end
reset()

local function serverKey(): string
	return if game.JobId ~= "" then game.JobId else "studio"
end

-- Adds to one counter of the current minute.
function MetricsFeed.count(counter: Counter, amount: number?)
	counts[counter] = (counts[counter] or 0) + (amount or 1)
end

-- The current minute so far, as the snapshot the feed would write.
function MetricsFeed.snapshot(): LaunchMetrics.Snapshot
	return {
		server = serverKey(),
		at = os.time(),
		version = game.PlaceVersion,
		players = #Players:GetPlayers(),
		peakPlayers = peak,
		joins = counts["joins"] or 0,
		leaves = counts["leaves"] or 0,
		purchases = counts["purchases"] or 0,
		coinsEarned = counts["coinsEarned"] or 0,
		coinsSpent = counts["coinsSpent"] or 0,
		drills = counts["drills"] or 0,
		errors = counts["errors"] or 0,
		fps = if frameSeconds > 0 then frames / frameSeconds else 60,
		memoryMb = Stats:GetTotalMemoryUsageMb(),
	}
end

local function publish()
	local snapshot = MetricsFeed.snapshot()
	reset()
	local holder = script.Parent
	if holder ~= nil then
		holder:SetAttribute("MetricsSnapshot", HttpService:JSONEncode(snapshot))
	end
	if not FlagService.enabled("metrics") then
		return
	end
	local ok, err = pcall(function()
		MemoryStoreService:GetSortedMap(Config.METRICS_MAP)
			:SetAsync(snapshot.server, snapshot, Config.METRICS_TTL_SECONDS)
	end)
	if not ok and not failedOnce then
		failedOnce = true
		print("[Metrics] the feed could not write to MemoryStore (" .. tostring(err) .. "). It keeps counting.")
	end
end

function MetricsFeed.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(function()
		MetricsFeed.count("joins")
		peak = math.max(peak, #Players:GetPlayers())
	end)
	Players.PlayerRemoving:Connect(function()
		MetricsFeed.count("leaves")
	end)
	GameEvents.fired:Connect(function(_player: Player, event: string)
		if event == "purchase" or event == "upgrade" then
			MetricsFeed.count("purchases")
		end
	end)
	ScriptContext.Error:Connect(function()
		MetricsFeed.count("errors")
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		debug.profilebegin("MetricsFeed")
		frames += 1
		frameSeconds += dt
		debug.profileend()
	end)
	task.spawn(function()
		while true do
			task.wait(Config.METRICS_SECONDS)
			publish()
		end
	end)
end

return MetricsFeed
