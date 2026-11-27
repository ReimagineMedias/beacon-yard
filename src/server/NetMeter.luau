--!strict

-- The server's network budget, measured. Every system that sends to
-- clients through Remotes reports its payload here, and report() answers
-- "how many bytes per second does an average player receive from each
-- system?" against the budgets in Config.NET_BUDGETS. The numbers are
-- estimates of the payload (NetBudget.payloadBytes); Studio's Network
-- Stats (Shift+F3 in Play) show the real total with the engine's own
-- overhead, so use both: this table finds the system, Network Stats
-- confirms the fix.
--
-- In Play, ServerScriptService.Server:GetAttribute("NetReport") holds the
-- latest report as one line per system, refreshed every few seconds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetBudget = require(Shared:WaitForChild("NetBudget"))
local Config = require(Shared:WaitForChild("Config"))

local WINDOW_SECONDS = 10
local REPORT_SECONDS = 5

local NetMeter = {}
NetMeter.deps = {}

local meter = NetBudget.new(WINDOW_SECONDS)
local started = false

-- Records one send of `bytes` to `recipients` players.
function NetMeter.sent(system: string, bytes: number, recipients: number)
	if recipients <= 0 then
		return
	end
	meter:record(system, bytes * recipients, os.clock())
end

-- Records one send of value (a remote payload) to `recipients` players.
function NetMeter.sentValue(system: string, value: unknown, recipients: number)
	NetMeter.sent(system, NetBudget.payloadBytes(value), recipients)
end

-- Bytes per second per player for each system, with its budget.
function NetMeter.report(): { NetBudget.Row }
	local players = math.max(1, #Players:GetPlayers())
	local rows = meter:report(os.clock(), Config.NET_BUDGETS)
	for _, row in rows do
		row.bytesPerSecond /= players
		local budget = row.budget
		row.over = budget ~= nil and row.bytesPerSecond > budget
	end
	return rows
end

function NetMeter.format(rows: { NetBudget.Row }): string
	local lines = {}
	for _, row in rows do
		table.insert(
			lines,
			string.format(
				"%s %.0f B/s%s%s",
				row.system,
				row.bytesPerSecond,
				if row.budget ~= nil then string.format(" of %d", row.budget) else "",
				if row.over then " OVER" else ""
			)
		)
	end
	return table.concat(lines, "\n")
end

function NetMeter.start()
	if started then
		return
	end
	started = true
	local holder = script.Parent
	task.spawn(function()
		while true do
			task.wait(REPORT_SECONDS)
			if holder ~= nil then
				holder:SetAttribute("NetReport", NetMeter.format(NetMeter.report()))
			end
		end
	end)
end

return NetMeter
