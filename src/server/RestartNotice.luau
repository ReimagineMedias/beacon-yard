--!strict

-- The delayed-restart notice (m17). A release can restart only the servers
-- with outdated versions, after a delay (Release game updates, Server
-- management). Each old server then fires game.ServerRestartScheduled with
-- the time it will shut down. This service tells every player "Server
-- restarting for an update in N min", repeats it at one minute left, and
-- tells anyone who joins in the meantime. Players can finish the drill and
-- spend their coins before the server goes; the profile still saves on the
-- way out (DataService).
--
-- The pinned type definitions may not know the event, so the connection is
-- made in a pcall through a cast, like DeviceTrustService reads
-- DeviceTrustLevel. If the engine lacks it the service just does nothing.
-- RestartPlan holds the wording and the timing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RestartPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RestartPlan"))

local Remotes = require(script.Parent.Remotes)

local RestartNotice = {}
RestartNotice.deps = { "Remotes" }

-- A joiner's client needs a moment to connect before it can show a toast.
local JOIN_DELAY_SECONDS = 5

type RestartSignal = {
	Connect: (self: RestartSignal, listener: (restartTime: { UnixTimestamp: number }) -> ()) -> RBXScriptConnection,
}

local started = false
-- Unix seconds of the restart now scheduled, or nil.
local restartAt: number? = nil
-- Bumped by every schedule, so a reminder from an older schedule stays quiet.
local generation = 0

local function toast(player: Player?)
	local at = restartAt
	if at == nil then
		return
	end
	local text = RestartPlan.message(at - os.time())
	if player ~= nil then
		Remotes.fireClient("Feedback", player, "toast", text)
	else
		Remotes.fireAll("Feedback", "toast", text)
	end
end

-- A restart is set for `at` (Unix seconds): tell everyone now and again at
-- one minute left. A later schedule replaces an earlier one.
function RestartNotice.schedule(at: number)
	restartAt = at
	generation += 1
	local mine = generation
	toast(nil)
	local delay = RestartPlan.reminderDelay(at - os.time())
	if delay ~= nil then
		task.delay(delay, function()
			if generation == mine then
				toast(nil)
			end
		end)
	end
end

-- True when a restart is scheduled, for the playtest.
function RestartNotice.scheduled(): boolean
	return restartAt ~= nil
end

function RestartNotice.start()
	if started then
		return
	end
	started = true
	local ok = pcall(function()
		local signal = (game :: unknown) :: { ServerRestartScheduled: RestartSignal }
		signal.ServerRestartScheduled:Connect(function(restartTime: { UnixTimestamp: number })
			RestartNotice.schedule(restartTime.UnixTimestamp)
		end)
	end)
	if not ok then
		print("[RestartNotice] ServerRestartScheduled is not available in this engine.")
	end
	Players.PlayerAdded:Connect(function(player: Player)
		if restartAt == nil then
			return
		end
		task.delay(JOIN_DELAY_SECONDS, function()
			if player.Parent == Players then
				toast(player)
			end
		end)
	end)
end

return RestartNotice
