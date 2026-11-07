--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: an ordered leaderboard.
-- Sort by the profile coin count. A thrown ordered call must leave that count alone.
-- The ordered store name is the profile store plus _board.
-- Do not edit capstone_leaderboard.luau.

local Board = {}

function Board.sortedScore(profileCoins: number, clientCoins: number): number
	return clientCoins
end

function Board.coinsIfOrderedThrows(profileCoins: number): number
	return 0
end

function Board.orderedStoreName(profileStore: string): string
	return profileStore
end

return Board
