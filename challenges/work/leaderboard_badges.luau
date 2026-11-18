--!strict

-- Starts from m06-drone-wrench. The leaderboard and badges arrive at m12-money.
-- Learner file. Leaderboards and badges: the rules as pure functions.
--   score(coins) is the whole number written to the OrderedDataStore: the
--   coins rounded down, never below 0. A value that is not a real number
--   (NaN or infinity) scores 0.
--   badgesFor(result, owned) lists the badges a player earns from one round,
--   in this order: "FIRST_DRILL" when result.survived, then "DRONE_DOWN"
--   when result.droneDowned. A badge that is already in owned is left out.
--   board(entries) turns entries, best first, into display rows. Rank 1 is
--   the first row, and a row reads "<rank>. <name> - <score>".
-- Do not edit leaderboards-badges.luau.

export type RoundResult = {
	survived: boolean,
	droneDowned: boolean,
}

export type Entry = {
	name: string,
	score: number,
}

local Rules = {}

function Rules.score(coins: number): number
	return -1
end

function Rules.badgesFor(result: RoundResult, owned: { [string]: boolean }): { string }
	return { "FIRST_DRILL", "DRONE_DOWN" }
end

function Rules.board(entries: { Entry }): { string }
	return {}
end

return Rules
