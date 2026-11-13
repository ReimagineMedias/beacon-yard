--!strict

-- One experience can hold many places, and from m11 Beacon Yard uses two:
-- a Lobby, where players wait and queue, and the Yard, where a match
-- runs. Both places run this same code. The place a server is running in
-- (game.PlaceId) decides which half boots:
--
--   Lobby  PlaceId is Ids.PLACE_ID (the experience's start place)
--   Match  PlaceId is Ids.YARD_PLACE_ID
--   Solo   anything else: an unpublished place, Studio, or an experience
--          where the two ids are still 0
--
-- Solo is the game as it was up to m09: one place, the yard, no queue and
-- no teleports. It is also what every test run uses, so a fresh clone
-- plays exactly as before. Lobby and Match need both ids, because a
-- lobby with nowhere to send players, or a match with nowhere to send
-- them back, is not a working pair.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ids = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ids")) :: {
	PLACE_ID: number,
	YARD_PLACE_ID: number,
}

export type Role = "Lobby" | "Match" | "Solo"

local PlaceRole = {}

-- Pure, so a test can try every combination of ids.
function PlaceRole.resolve(placeId: number, lobbyId: number, yardId: number): Role
	if lobbyId <= 0 or yardId <= 0 then
		return "Solo"
	end
	if placeId == lobbyId then
		return "Lobby"
	end
	if placeId == yardId then
		return "Match"
	end
	return "Solo"
end

function PlaceRole.current(): Role
	return PlaceRole.resolve(game.PlaceId, Ids.PLACE_ID, Ids.YARD_PLACE_ID)
end

-- True when the two ids are set, so the game can warn once when they are
-- not.
function PlaceRole.configured(): boolean
	return Ids.PLACE_ID > 0 and Ids.YARD_PLACE_ID > 0
end

return PlaceRole
