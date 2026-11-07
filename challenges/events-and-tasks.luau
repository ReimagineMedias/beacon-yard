--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the events chapter.
-- Run during Play, after boot:
--   require(game.ReplicatedStorage.GameTests.challenges["events-and-tasks"]).run()
-- The boot probe must already have written SchedulerOrder.
-- Not part of the default suite.

local NAME = "events_scheduler_order"
local EXPECTED = "spawn,now,defer"

type Ctx = {
	player: Player?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: Ctx?)
	local value = workspace:GetAttribute("SchedulerOrder")
	if value == EXPECTED then
		pass(NAME)
		return
	end
	fail(NAME, "SchedulerOrder is " .. tostring(value) .. ", expected " .. EXPECTED)
end

return {
	name = "events-and-tasks",
	milestone = "m06-drone-wrench",
	run = run,
}
