--!strict

-- Starts from m14-ship.
-- Learner file. Two producer rules from the producing-a-live-game lesson.
-- Do not edit producing-a-live-game.luau.
--
-- A roadmap has to fit the days you have, and a launch needs a verdict you
-- wrote down before the playtest numbers came in. Both are plain arithmetic
-- once the rules are clear.

local Plan = {}

export type Task = {
	name: string,
	days: number,
	must: boolean,
}

export type Playtest = {
	players: number,
	returnedD1: number,
	returnedD7: number?,
	sessions: number,
	crashedSessions: number,
}

export type Targets = {
	minPlayers: number,
	d1: number,
	d7: number?,
	maxCrashRate: number,
}

-- Cut a roadmap to fit capacityDays. Every must task is kept. Then walk
-- the list in order and keep each other task that still fits in the days
-- left; skip one that does not fit and keep walking. Returns the kept
-- names in the order of the list, or nil when the must tasks alone do not
-- fit (cut a must or move the date: that is a decision, not arithmetic).
function Plan.cut(tasks: { Task }, capacityDays: number): { string }?
	local kept = {}
	for _, task in tasks do
		table.insert(kept, task.name)
	end
	return kept
end

-- part divided by whole, a fraction between 0 and 1. 0 when whole is 0 or
-- less.
function Plan.rate(part: number, whole: number): number
	return part / whole
end

-- The launch verdict, written before the playtest. Returns the verdict and
-- the list of reasons, in this order of checks:
--   "not enough data", { "players" }  fewer players than minPlayers
--   "not enough data", { "d7" }       targets.d7 is set, the playtest has
--                                      no returnedD7 yet
--   "no-go", reasons                   any of these, in this order:
--                                      "crash" crash rate above maxCrashRate
--                                      "d1"    D1 retention below d1
--                                      "d7"    D7 retention below d7
--   "go", {}                           everything met
function Plan.verdict(playtest: Playtest, targets: Targets): (string, { string })
	return "go", {}
end

return Plan
