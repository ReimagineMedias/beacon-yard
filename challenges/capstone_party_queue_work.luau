--!strict

-- Starts from m14-ship.
-- Learner file. Capstone project 6: atomic party matchmaking queue.
-- Do not edit capstone_party_queue.luau.
--
-- Rules:
--   1. Each party is { members = { userId, ... }, at = timestamp }.
--      Remove duplicate userIds across the queue (first appearance wins, in
--      join order). Drop any party left with 0 unique members.
--   2. Never split a party across two matches.
--   3. A party with more unique members than maxSize cannot fit in any match;
--      leave it in waiting without blocking smaller parties behind it.
--   4. Build matches greedily in join order: start a match with the earliest
--      unused party that fits, then scan later unused parties in join order to
--      fill remaining seats up to maxSize.
--   5. Emit a match when #players == maxSize, OR when (now - oldestAt >=
--      waitSeconds and #players >= minPlayers). Otherwise return its parties to
--      waiting, keeping original join order across all waiting parties.
--   6. Never mutate the caller's input tables.

export type Party = {
	members: { number },
	at: number,
}

local PartyQueue = {}

function PartyQueue.planMatches(
	parties: { Party },
	now: number,
	maxSize: number,
	minPlayers: number,
	waitSeconds: number
): ({ { number } }, { Party })
	local _ = now + maxSize + minPlayers + waitSeconds
	return {}, parties
end

return PartyQueue
