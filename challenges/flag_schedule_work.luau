--!strict

-- Starts from m14-ship.
-- Learner file for the flag-schedule challenge. The Scrap Rush event is
-- on or off by hand. A real event also has a start and an end: "double
-- coins from Friday at six until Monday morning", set once in the config
-- and then left alone. activeNow() decides whether the event is on at a
-- given time.
-- challenges/flag-schedule.luau asserts the rules. Do not edit it.

export type Event = {
	-- The switch. false means off whatever the dates say.
	enabled: boolean,
	-- os.time() values. A missing one means that side is open.
	startsAt: number?,
	endsAt: number?,
}

local Work = {}

-- Today the dates are ignored. Make the event active only when it is
-- enabled, now is not before startsAt, and now is before endsAt. The
-- start counts as inside the event and the end does not.
function Work.activeNow(event: Event, _now: number): boolean
	return event.enabled
end

return Work
