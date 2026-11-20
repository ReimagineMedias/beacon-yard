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
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local value = workspace:GetAttribute("SchedulerOrder")
	if value == EXPECTED then
		expect(NAME, true, "")
		return
	end
	expect(NAME, false, "SchedulerOrder is " .. tostring(value) .. ", expected " .. EXPECTED)
end

return {
	name = "events-and-tasks",
	milestone = "m06-drone-wrench",
	run = run,
}
