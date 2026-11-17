--!strict

-- Starts from m14-ship.
-- Level 3 check for a scheduled event flag. Pure Luau; it needs no
-- server and no config. Not part of the default suite. Asserts
-- flag_schedule_work.

local Work = require(script.Parent:WaitForChild("flag_schedule_work")) :: {
	activeNow: (event: { enabled: boolean, startsAt: number?, endsAt: number? }, now: number) -> boolean,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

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

return {
	name = "flag-schedule",
	milestone = "m14-ship",
	run = function(ctx: ChallengeCtx?)
		expect(
			ctx,
			"schedule_switch_off",
			not Work.activeNow({ enabled = false, startsAt = 100, endsAt = 200 }, 150),
			"a disabled event is off even inside its dates"
		)
		expect(ctx, "schedule_no_dates", Work.activeNow({ enabled = true }, 150), "no dates means on")
		expect(
			ctx,
			"schedule_before_start",
			not Work.activeNow({ enabled = true, startsAt = 100, endsAt = 200 }, 99),
			"one second before the start is still off"
		)
		expect(
			ctx,
			"schedule_start_inclusive",
			Work.activeNow({ enabled = true, startsAt = 100, endsAt = 200 }, 100),
			"the start second is inside the event"
		)
		expect(
			ctx,
			"schedule_end_exclusive",
			not Work.activeNow({ enabled = true, startsAt = 100, endsAt = 200 }, 200),
			"the end second is outside the event"
		)
		expect(
			ctx,
			"schedule_only_end",
			Work.activeNow({ enabled = true, endsAt = 200 }, 50)
				and not Work.activeNow({ enabled = true, endsAt = 200 }, 250),
			"with only an end, the event is on until then"
		)
		expect(
			ctx,
			"schedule_only_start",
			not Work.activeNow({ enabled = true, startsAt = 100 }, 50)
				and Work.activeNow({ enabled = true, startsAt = 100 }, 5000),
			"with only a start, the event is on from then"
		)
	end,
}
