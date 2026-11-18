--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Custom character controllers: the server's sanity check on a
-- move the client reports. The client moves its own character, so the server
-- only asks whether the move was possible at the player's walk speed.
-- Horizontal distance only (falling is allowed), 25% tolerance plus 2 studs
-- of slack for lag, and NaN or infinite positions are always rejected.
-- Do not edit custom-character-controllers.luau.

local MoveCheck = {}

MoveCheck.TOLERANCE = 1.25
MoveCheck.SLACK_STUDS = 2

function MoveCheck.isPlausible(fromPos: Vector3, toPos: Vector3, dt: number, walkSpeed: number): boolean
	return (toPos - fromPos).Magnitude <= walkSpeed * dt
end

return MoveCheck
