--!strict

-- Starts from track/b-swarm-rescue (the Track B starter branch). On m17-live-season,
-- the healthy game, it passes by design. On the starter branch it fails until
-- you fix it.
-- Capstone part 3, Track B: swarm rescue. The check runs the m15 load harness
-- with 50 bots, 40 crawlers and 20 seconds (ServerScriptService.RunLoadTest),
-- then a soak of 300 joins and leaves. It passes when:
--   * every system in Config.FRAME_BUDGETS_MS is at or under its budget (p95).
--     Frame is the server's own work per frame (Stats.HeartbeatTime), not
--     the time between frames; the FrameInterval line is info with no
--     budget and is ignored here;
--   * a player receives under 15 KB/s in total (NetMeter, the last 10 seconds
--     of the load);
--   * the soak leaves under 2% of its scopes behind (PlayerScopes.count).
-- Not part of the default suite. Run it in Play from the server command bar:
--   game.ServerScriptService.RunGameTests:Invoke("track-b-rescue", "track-b-rescue")
-- The runner requires it in the server script's require cache. It takes about
-- half a minute and needs the network (the harness builds its bots from a
-- default R15 rig). It reads no learner file: you fix the game itself.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: {
	FRAME_BUDGETS_MS: { [string]: number },
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

type Scope = { Add: (self: Scope, item: () -> ()) -> () }

local BOTS = 50
local CRAWLERS = 40
local SECONDS = 20
-- A player may receive this many bytes a second from all systems together.
local RECEIVE_LIMIT = 15 * 1024
local SOAK_PLAYERS = 300
-- At most this share of the soaked scopes may stay behind.
local LEAK_LIMIT = 0.02

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function serverModule(name: string): ModuleScript
	local child = ServerScriptService:WaitForChild("Server"):WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

-- LoadHarness.format prints "<system>  <p50>  <p95>  <budget>[  OVER]" per
-- line after a header (the budget is "info" for FrameInterval, and a line
-- may end with a "(note)"). Returns the p95 for each system it lists;
-- overBudget below looks only at the systems that have a budget.
local function parseP95(report: string): { [string]: number }
	local p95: { [string]: number } = {}
	for line in string.gmatch(report, "[^\n]+") do
		local system, value = string.match(line, "^(%S+)%s+[%d%.]+%s+([%d%.]+)%s+%S+")
		if system ~= nil and value ~= nil then
			p95[system] = tonumber(value)
		end
	end
	return p95
end

-- The systems that are missing from the report or over their budget, as
-- readable lines. Empty when every budget holds.
local function overBudget(p95: { [string]: number }, budgets: { [string]: number }): { string }
	local problems: { string } = {}
	local names: { string } = {}
	for name in budgets do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local measured = p95[name]
		if measured == nil then
			table.insert(problems, name .. " is not in the report")
		elseif measured > budgets[name] then
			table.insert(problems, string.format("%s p95 %.3f ms > %.2f ms", name, measured, budgets[name]))
		end
	end
	return problems
end

local function run(ctx: ChallengeCtx?)
	local loadTest = ServerScriptService:WaitForChild("RunLoadTest", 10)
	if loadTest == nil or not loadTest:IsA("BindableFunction") then
		expect(ctx, "load_budgets", false, "ServerScriptService.RunLoadTest is missing: run this in Play on the server")
		return
	end

	local ok, report: unknown = pcall(function()
		return loadTest:Invoke(BOTS, CRAWLERS, SECONDS)
	end)
	if not ok or typeof(report) ~= "string" then
		expect(ctx, "load_budgets", false, "the load test failed: " .. tostring(report))
		return
	end

	local problems = overBudget(parseP95(report), Config.FRAME_BUDGETS_MS)
	expect(
		ctx,
		"load_budgets",
		#problems == 0,
		table.concat(problems, "; ") .. " (" .. BOTS .. " bots, " .. CRAWLERS .. " crawlers)"
	)

	-- NetMeter's window is the last 10 seconds, which the load just filled.
	local NetMeter = require(serverModule("NetMeter")) :: {
		report: () -> { { system: string, bytesPerSecond: number } },
	}
	local total = 0
	local parts: { string } = {}
	for _, row in NetMeter.report() do
		total += row.bytesPerSecond
		table.insert(parts, string.format("%s %.0f", row.system, row.bytesPerSecond))
	end
	expect(
		ctx,
		"receive_rate",
		total < RECEIVE_LIMIT,
		string.format(
			"%.0f B/s per player, limit %d (%s)",
			total,
			RECEIVE_LIMIT,
			if #parts > 0 then table.concat(parts, ", ") else "no traffic recorded"
		)
	)

	-- Soak: fake players (plain tables) join and leave through PlayerScopes,
	-- the way the playtest leak_scope does.
	local PlayerScopes = require(serverModule("PlayerScopes")) :: {
		For: (player: Player) -> Scope,
		release: (player: Player) -> (),
		count: () -> number,
	}
	local before = PlayerScopes.count()
	for index = 1, SOAK_PLAYERS do
		local fake = ({ index = index } :: unknown) :: Player
		PlayerScopes.For(fake):Add(function() end)
		PlayerScopes.release(fake)
	end
	local left = PlayerScopes.count() - before
	expect(
		ctx,
		"soak_leaks",
		left <= SOAK_PLAYERS * LEAK_LIMIT,
		string.format("%d of %d scopes were still held after their players left (limit 2%%)", left, SOAK_PLAYERS)
	)
	print("TEST SUITE DONE")
end

return {
	name = "track-b-rescue",
	milestone = "m17-live-season",
	run = run,
	parseP95 = parseP95,
	overBudget = overBudget,
}
