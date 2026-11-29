--!nocheck
-- The launch-day dashboard (m17). Reads every server's last minute from
-- the MemoryStore sorted map MetricsFeed writes (Config.METRICS_MAP)
-- through Open Cloud, adds them up with LaunchMetrics, and prints the
-- summary and its alerts. --json writes the summary for a web dashboard;
-- --watch repeats every minute. --sample uses made-up servers instead of
-- Open Cloud, to try it with no key.
--
-- Usage (from the repo root):
--   lune run scripts/lune/launch-dashboard -- --universe <id> [--map NAME] [--json FILE] [--watch]
--   lune run scripts/lune/launch-dashboard -- --sample
-- The key comes from ROBLOX_API_KEY (MemoryStore sorted map read, on the
-- experience) and is never printed. The universe id can also come from
-- ROBLOX_UNIVERSE_ID.

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local DataModel = require("./lib/datamodel")

DataModel.mount(".", {})
local Config = DataModel.shared("Config")
local LaunchMetrics = DataModel.shared("LaunchMetrics")

local args = process.args
local function option(name: string): string?
	for index, arg in args do
		if arg == name then
			return args[index + 1]
		end
	end
	return nil
end
local function has(name: string): boolean
	return table.find(args, name) ~= nil
end

local function fail(message: string)
	print("launch-dashboard: " .. message)
	process.exit(1)
end

local function sample(now: number)
	local snapshots = {}
	for index = 1, 6 do
		table.insert(snapshots, {
			server = "sample-" .. index,
			at = now - index * 5,
			version = if index == 6 then 41 else 42,
			players = 8 + index,
			peakPlayers = 10 + index,
			joins = index,
			leaves = index - 1,
			purchases = index % 3,
			coinsEarned = 300 + index * 40,
			coinsSpent = 120 + index * 30,
			drills = 4,
			errors = if index == 3 then 9 else 0,
			fps = if index == 2 then 38 else 59,
			memoryMb = 1100 + index * 50,
		})
	end
	return snapshots
end

local function fetch(universe: string, map: string, key: string)
	local snapshots = {}
	local pageToken = nil
	repeat
		local url = string.format(
			"https://apis.roblox.com/cloud/v2/universes/%s/memory-store/sorted-maps/%s/items?maxPageSize=100%s",
			universe,
			net.urlEncode(map),
			if pageToken then "&pageToken=" .. net.urlEncode(pageToken) else ""
		)
		local response = net.request({ url = url, headers = { ["x-api-key"] = key } })
		if not response.ok then
			fail("Open Cloud gave " .. tostring(response.statusCode) .. " " .. response.body)
		end
		local body = serde.decode("json", response.body)
		for _, item in body.items or {} do
			local snapshot = LaunchMetrics.read(item.value)
			if snapshot then
				table.insert(snapshots, snapshot)
			end
		end
		pageToken = body.nextPageToken
	until pageToken == nil or pageToken == ""
	return snapshots
end

local function report(snapshots, now: number)
	local summary = LaunchMetrics.aggregate(snapshots, now, Config.METRICS_SECONDS * 2)
	print(string.format("servers %d (stale %d)   CCU %d", summary.servers, summary.staleServers, summary.ccu))
	print(
		string.format(
			"per minute: joins %d  leaves %d  purchases %d  drills %d  errors %d",
			summary.joinsPerMinute,
			summary.leavesPerMinute,
			summary.purchasesPerMinute,
			summary.drillsPerMinute,
			summary.errorsPerMinute
		)
	)
	print(
		string.format(
			"coins per minute: in %d  out %d   fps mean %.0f worst %.0f   memory max %.0f MB",
			summary.coinsEarnedPerMinute,
			summary.coinsSpentPerMinute,
			summary.meanFps,
			summary.worstFps,
			summary.maxMemoryMb
		)
	)
	local versions = {}
	for version, count in summary.versions do
		table.insert(versions, string.format("v%s on %d", version, count))
	end
	table.sort(versions)
	print("versions: " .. table.concat(versions, ", "))
	local alerts = LaunchMetrics.alerts(summary, LaunchMetrics.DEFAULT_THRESHOLDS)
	for _, alert in alerts do
		print("ALERT " .. alert)
	end
	if #alerts == 0 then
		print("no alerts")
	end
	local out = option("--json")
	if out then
		fs.writeFile(out, serde.encode("json", { at = now, summary = summary, alerts = alerts }, true))
		print("wrote " .. out)
	end
end

local function once()
	local now = os.time()
	if has("--sample") then
		report(sample(now), now)
		return
	end
	local universe = option("--universe") or process.env.ROBLOX_UNIVERSE_ID
	local key = process.env.ROBLOX_API_KEY
	if universe == nil or not string.match(universe, "^%d+$") then
		fail("pass --universe <id> (or set ROBLOX_UNIVERSE_ID), or use --sample")
	end
	if key == nil or key == "" then
		fail("set ROBLOX_API_KEY, or use --sample")
	end
	report(fetch(universe, option("--map") or Config.METRICS_MAP, key), now)
end

once()
while has("--watch") do
	task.wait(Config.METRICS_SECONDS)
	print("")
	once()
end
