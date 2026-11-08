--!strict

-- The scrap crawler's decisions, with no Roblox objects in them. Giving
-- the brain plain numbers and getting a plain answer back means a test
-- can check every rule without a crawler, a path or a Play session.
-- CrawlerService asks these questions a few times a second and does the
-- work (compute a path, move, bite).
--
-- States:
--   Idle     nobody to chase, or the last path failed
--   Chase    a target in sight and a path to it
--   Attack   the target is within biting range
--   Stunned  the wrench landed; nothing else matters until it wears off
-- A stun beats everything. A finished stun goes back to Idle first, so
-- the crawler looks around again before it chases.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	CRAWLER_ATTACK_RANGE: number,
	CRAWLER_SIGHT_RANGE: number,
	CRAWLER_REPATH_DISTANCE: number,
	CRAWLER_MIN_REPATH_SECONDS: number,
}

export type State = "Idle" | "Chase" | "Attack" | "Stunned"

export type Facts = {
	stunned: boolean,
	-- Distance to the target, or nil when there is none.
	targetDistance: number?,
	-- True when the last ComputeAsync did not return a path.
	pathFailed: boolean,
}

local CrawlerBrain = {}

function CrawlerBrain.nextState(state: State, facts: Facts): State
	if facts.stunned then
		return "Stunned"
	end
	if state == "Stunned" then
		return "Idle"
	end
	local distance = facts.targetDistance
	if distance == nil then
		return "Idle"
	end
	if distance <= Config.CRAWLER_ATTACK_RANGE then
		return "Attack"
	end
	if distance <= Config.CRAWLER_SIGHT_RANGE and not facts.pathFailed then
		return "Chase"
	end
	return "Idle"
end

-- Whether to call ComputeAsync again. now and lastPathAt are seconds,
-- targetMoved is how far the target moved since the last path, and
-- blockedAhead is true when the path was blocked at or ahead of the next
-- waypoint, or the crawler has stopped making progress. A path costs real
-- time on the server, so the answer is no until the interval has passed.
function CrawlerBrain.shouldRepath(now: number, lastPathAt: number, targetMoved: number, blockedAhead: boolean): boolean
	if blockedAhead then
		return true
	end
	if now - lastPathAt < Config.CRAWLER_MIN_REPATH_SECONDS then
		return false
	end
	return targetMoved >= Config.CRAWLER_REPATH_DISTANCE
end

-- The agent the navigation mesh is built for, as the table
-- PathfindingService:CreatePath takes. The crawler is 3 studs wide and 2
-- tall, so a gap a player squeezes through is a gap it can use too, and a
-- Costs table here would make it prefer or avoid a material.
function CrawlerBrain.agentParams(): { [string]: unknown }
	return {
		AgentRadius = 2,
		AgentHeight = 3,
		AgentCanJump = true,
		AgentCanClimb = false,
		WaypointSpacing = 4,
	}
end

return CrawlerBrain
