--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the npc-pathfinding Level 3 challenge: the brain of
-- the scrap crawler planned for m08-crawler, as two pure functions.
-- This version always chases and re-paths on every call, which is the
-- frame-time spike the lesson warns about.
-- challenges/npc-pathfinding.luau asserts the rules from the lesson.

export type CrawlerState = "Idle" | "Chase" | "Attack" | "Stunned"

export type CrawlerFacts = {
	stunned: boolean,
	-- Distance to the nearest living player, or nil when there is none.
	targetDistance: number?,
	-- True when the last ComputeAsync did not return a path.
	pathFailed: boolean,
}

local Work = {}

Work.ATTACK_RANGE = 4
Work.SIGHT_RANGE = 40
Work.REPATH_DISTANCE = 6
Work.MIN_REPATH_INTERVAL = 0.5

-- The next state, from the state table in the lesson.
function Work.nextState(_state: CrawlerState, _facts: CrawlerFacts): CrawlerState
	return "Chase"
end

-- Whether to call ComputeAsync again. now and lastPathAt are seconds,
-- targetMoved is how far the target moved since the last path, and
-- blockedAhead is true when Path.Blocked fired at or ahead of the next
-- waypoint.
function Work.shouldRepath(_now: number, _lastPathAt: number, _targetMoved: number, _blockedAhead: boolean): boolean
	return true
end

return Work
