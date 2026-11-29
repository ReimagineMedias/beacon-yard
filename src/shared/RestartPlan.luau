--!strict

-- The wording and timing of the delayed-restart notice (m17). When a
-- release uses "restart only servers with outdated versions", Roblox tells
-- each old server when it will shut down (DataModel.ServerRestartScheduled)
-- and RestartNotice warns the players on it. This module is the pure part:
-- how many minutes to say, the text, and when to repeat it. Pure: no
-- requires and no Roblox calls, so a spec can try every case.

local RestartPlan = {}

-- The reminder comes this many seconds before the restart.
RestartPlan.REMINDER_SECONDS = 60

-- Whole minutes to say, rounded up and never below 1: 61 s is "2 min", 5 s
-- is "1 min", so the number never promises more time than there is.
function RestartPlan.minutes(secondsLeft: number): number
	return math.max(1, math.ceil(secondsLeft / 60))
end

-- The toast text for `secondsLeft` seconds before the restart.
function RestartPlan.message(secondsLeft: number): string
	return string.format("Server restarting for an update in %d min", RestartPlan.minutes(secondsLeft))
end

-- Seconds to wait before the last reminder, or nil when that moment has
-- already come (a restart one minute away or closer only gets the first
-- notice).
function RestartPlan.reminderDelay(secondsLeft: number): number?
	local delay = secondsLeft - RestartPlan.REMINDER_SECONDS
	if delay <= 0 then
		return nil
	end
	return delay
end

return RestartPlan
