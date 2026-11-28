--!strict

-- Pure rules for the two-lever beacon repair and the crew goal.
-- The server passes in who pulled which lever and when, and who is present.
-- The repair shows only with at least two players in the server.
-- It finishes only when two different present players pull within 1.5 seconds.
-- One player can hold one lever at a time.
-- A crew goal counts each player for at most half of it, and never passes it.
-- This is the finished version of the designing-for-groups challenge.

local Coop = {}

Coop.MIN_PLAYERS = 2
Coop.WINDOW_SECONDS = 1.5
Coop.MAX_SHARE = 0.5

export type Pull = { userId: number, at: number }
export type Levers = { left: Pull?, right: Pull? }

function Coop.available(playerCount: number): boolean
	return playerCount >= Coop.MIN_PLAYERS
end

function Coop.pull(levers: Levers, lever: string, userId: number, now: number): Levers
	if lever ~= "left" and lever ~= "right" then
		return levers
	end
	local nextLevers: Levers = { left = levers.left, right = levers.right }
	local pulled: Pull = { userId = userId, at = now }
	if lever == "left" then
		nextLevers.left = pulled
		if nextLevers.right and nextLevers.right.userId == userId then
			nextLevers.right = nil
		end
	else
		nextLevers.right = pulled
		if nextLevers.left and nextLevers.left.userId == userId then
			nextLevers.left = nil
		end
	end
	return nextLevers
end

function Coop.isRepaired(levers: Levers, now: number, present: { [number]: boolean }): boolean
	local left, right = levers.left, levers.right
	if left == nil or right == nil then
		return false
	end
	if left.userId == right.userId then
		return false
	end
	if present[left.userId] ~= true or present[right.userId] ~= true then
		return false
	end
	if math.abs(left.at - right.at) > Coop.WINDOW_SECONDS then
		return false
	end
	return now - math.max(left.at, right.at) <= Coop.WINDOW_SECONDS
end

function Coop.crewProgress(contributions: { [number]: number }, goal: number): number
	local cap = goal * Coop.MAX_SHARE
	local total = 0
	for _, amount in contributions do
		total += math.max(0, math.min(amount, cap))
	end
	return math.min(total, goal)
end

return Coop
