--!strict

-- The launch-day dashboard's numbers (m17). Every server writes one
-- snapshot a minute to a MemoryStore sorted map (MetricsFeed): its
-- players, joins and leaves, purchases, coins in and out, drills, script
-- errors, frame rate, memory and place version. A dashboard reads all of
-- them (lune run scripts/lune/launch-dashboard) and this module turns
-- them into one summary and a list of alerts. Pure, so the same code runs
-- in the dashboard command, the specs and Studio.
--
-- On launch day the questions are: how many players (CCU), are servers
-- healthy (frame rate, errors, memory), is the economy behaving (coins in
-- against coins out), are purchases arriving, and is every server on the
-- new version. Each alert names the number and the threshold it crossed.

export type Snapshot = {
	server: string,
	at: number,
	version: number,
	players: number,
	peakPlayers: number,
	joins: number,
	leaves: number,
	purchases: number,
	coinsEarned: number,
	coinsSpent: number,
	drills: number,
	errors: number,
	fps: number,
	memoryMb: number,
}

export type Summary = {
	servers: number,
	staleServers: number,
	ccu: number,
	joinsPerMinute: number,
	leavesPerMinute: number,
	purchasesPerMinute: number,
	coinsEarnedPerMinute: number,
	coinsSpentPerMinute: number,
	drillsPerMinute: number,
	errorsPerMinute: number,
	meanFps: number,
	worstFps: number,
	maxMemoryMb: number,
	versions: { [string]: number },
}

export type Thresholds = {
	minFps: number,
	maxErrorsPerServerMinute: number,
	maxMemoryMb: number,
	-- Coins earned over coins spent. Far above 1 for long means inflation.
	maxEarnSpendRatio: number,
}

local LaunchMetrics = {}

-- A snapshot is one minute of one server, so counts are per minute.
LaunchMetrics.WINDOW_SECONDS = 60

LaunchMetrics.DEFAULT_THRESHOLDS = {
	minFps = 45,
	maxErrorsPerServerMinute = 5,
	maxMemoryMb = 3000,
	maxEarnSpendRatio = 4,
} :: Thresholds

local FIELDS: { [string]: "string" | "number" } = {
	server = "string",
	at = "number",
	version = "number",
	players = "number",
	peakPlayers = "number",
	joins = "number",
	leaves = "number",
	purchases = "number",
	coinsEarned = "number",
	coinsSpent = "number",
	drills = "number",
	errors = "number",
	fps = "number",
	memoryMb = "number",
}

-- A stored value as a Snapshot, or nil when any field is missing or wrong.
function LaunchMetrics.read(raw: unknown): Snapshot?
	if typeof(raw) ~= "table" then
		return nil
	end
	local record = raw :: { [string]: unknown }
	for name, kind in FIELDS do
		local value = record[name]
		if typeof(value) ~= kind or (kind == "number" and value ~= value) then
			return nil
		end
	end
	return (record :: unknown) :: Snapshot
end

-- Adds every fresh snapshot up. A snapshot older than staleSeconds at
-- `now` is a server that stopped reporting: counted, not summed.
function LaunchMetrics.aggregate(snapshots: { Snapshot }, now: number, staleSeconds: number): Summary
	local summary: Summary = {
		servers = 0,
		staleServers = 0,
		ccu = 0,
		joinsPerMinute = 0,
		leavesPerMinute = 0,
		purchasesPerMinute = 0,
		coinsEarnedPerMinute = 0,
		coinsSpentPerMinute = 0,
		drillsPerMinute = 0,
		errorsPerMinute = 0,
		meanFps = 0,
		worstFps = 0,
		maxMemoryMb = 0,
		versions = {},
	}
	local fpsTotal = 0
	local worst = math.huge
	for _, snapshot in snapshots do
		if now - snapshot.at > staleSeconds then
			summary.staleServers += 1
			continue
		end
		summary.servers += 1
		summary.ccu += snapshot.players
		summary.joinsPerMinute += snapshot.joins
		summary.leavesPerMinute += snapshot.leaves
		summary.purchasesPerMinute += snapshot.purchases
		summary.coinsEarnedPerMinute += snapshot.coinsEarned
		summary.coinsSpentPerMinute += snapshot.coinsSpent
		summary.drillsPerMinute += snapshot.drills
		summary.errorsPerMinute += snapshot.errors
		fpsTotal += snapshot.fps
		worst = math.min(worst, snapshot.fps)
		summary.maxMemoryMb = math.max(summary.maxMemoryMb, snapshot.memoryMb)
		local version = tostring(snapshot.version)
		summary.versions[version] = (summary.versions[version] or 0) + 1
	end
	if summary.servers > 0 then
		summary.meanFps = fpsTotal / summary.servers
		summary.worstFps = worst
	end
	return summary
end

-- One line per threshold crossed, most urgent first. Empty means healthy.
function LaunchMetrics.alerts(summary: Summary, thresholds: Thresholds): { string }
	local alerts = {}
	if summary.servers == 0 then
		return { "no server has reported in the last window" }
	end
	if summary.worstFps < thresholds.minFps then
		table.insert(
			alerts,
			string.format("frame rate: worst server %.0f fps, under %d", summary.worstFps, thresholds.minFps)
		)
	end
	local errorsPerServer = summary.errorsPerMinute / summary.servers
	if errorsPerServer > thresholds.maxErrorsPerServerMinute then
		table.insert(
			alerts,
			string.format(
				"errors: %.1f a minute per server, over %d",
				errorsPerServer,
				thresholds.maxErrorsPerServerMinute
			)
		)
	end
	if summary.maxMemoryMb > thresholds.maxMemoryMb then
		table.insert(
			alerts,
			string.format("memory: %.0f MB on one server, over %d", summary.maxMemoryMb, thresholds.maxMemoryMb)
		)
	end
	local versionCount = 0
	for _ in summary.versions do
		versionCount += 1
	end
	if versionCount > 1 then
		table.insert(alerts, string.format("versions: servers run %d place versions", versionCount))
	end
	if summary.coinsSpentPerMinute > 0 then
		local ratio = summary.coinsEarnedPerMinute / summary.coinsSpentPerMinute
		if ratio > thresholds.maxEarnSpendRatio then
			table.insert(
				alerts,
				string.format("economy: %.1f coins earned per coin spent, over %g", ratio, thresholds.maxEarnSpendRatio)
			)
		end
	end
	if summary.staleServers > 0 then
		table.insert(alerts, string.format("stale: %d server(s) stopped reporting", summary.staleServers))
	end
	return alerts
end

return LaunchMetrics
