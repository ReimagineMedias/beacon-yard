--!strict

-- Starts from m06-drone-wrench. The lobby place arrives at m11-two-places.
-- Learner file. The lobby's teleport rules as pure functions.
--   matchId(data) reads TeleportData that arrived with a player. TeleportData
--   can be faked, so it only counts when it is a table whose matchId is a
--   string of 1 to 64 letters, digits or dashes. Anything else returns nil.
--   batches(players, size) splits user ids into groups of at most size, in
--   order. TeleportAsync moves at most 50 players per call, so size defaults
--   to 50. The caller's list is not changed.
--   shouldRetry(resultName) says whether a TeleportResult name is worth
--   trying again: "Failure" and "Flooded" are; every other name is not.
-- Do not edit lobby-and-teleport.luau.

local Teleport = {}

function Teleport.matchId(data: unknown): string?
	return "anything"
end

function Teleport.batches(players: { number }, size: number?): { { number } }
	return { players }
end

function Teleport.shouldRetry(resultName: string): boolean
	return true
end

return Teleport
