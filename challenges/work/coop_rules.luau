--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. The rules behind the two-lever beacon repair and the crew
-- goal from the designing-for-groups lesson, as pure functions with no
-- Roblox services in them. Do not edit designing-for-groups.luau.
--
-- The server would pass in what it already knows: which player pulled
-- which lever and when (workspace:GetServerTimeNow()), and the set of
-- players still in the server. That keeps the rules testable without two
-- real clients.
--
--   available(playerCount) says whether the repair shows at all. It needs
--   at least MIN_PLAYERS players in the server, so a solo player never sees
--   a job they cannot finish.
--
--   pull(levers, lever, userId, now) returns a NEW levers table with that
--   lever pulled by userId at now. lever is "left" or "right"; any other
--   name returns the old table unchanged. One player cannot hold both: if
--   userId already holds the other lever, that lever is let go (set to nil).
--   Never change the table you were given.
--
--   isRepaired(levers, now, present) is true only when:
--     both levers are pulled,
--     by two different userIds,
--     who are both in present (a set: present[userId] == true),
--     the two pulls are at most WINDOW_SECONDS apart,
--     and the later pull is at most WINDOW_SECONDS old at now.
--
--   crewProgress(contributions, goal) adds up a crew goal. contributions
--   maps userId to an amount. A negative amount counts as 0, one player
--   counts for at most goal * MAX_SHARE, and the total never passes goal.

local Coop = {}

Coop.MIN_PLAYERS = 2
Coop.WINDOW_SECONDS = 1.5
Coop.MAX_SHARE = 0.5

export type Pull = { userId: number, at: number }
export type Levers = { left: Pull?, right: Pull? }

function Coop.available(playerCount: number): boolean
	return true
end

function Coop.pull(levers: Levers, lever: string, userId: number, now: number): Levers
	return levers
end

function Coop.isRepaired(levers: Levers, now: number, present: { [number]: boolean }): boolean
	return levers.left ~= nil and levers.right ~= nil
end

function Coop.crewProgress(contributions: { [number]: number }, goal: number): number
	local total = 0
	for _, amount in contributions do
		total += amount
	end
	return total
end

return Coop
