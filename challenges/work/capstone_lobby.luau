--!strict

-- Starts from m06-drone-wrench. The lobby place arrives at m11-two-places.
-- Learner file. Capstone project 7: the lobby queue, written from scratch.
-- formMatches turns the queue (user ids in join order) into matches for
-- reserved yard servers. Full matches first, in join order. A leftover
-- group of at least minPlayers also starts. Anyone else keeps waiting.
-- A user id that is in the queue twice counts once.
-- Do not edit capstone_lobby.luau.

local Lobby = {}

function Lobby.formMatches(queue: { number }, size: number, minPlayers: number): ({ { number } }, { number })
	return {}, queue
end

return Lobby
