--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the publishing Level 3 challenge.
-- Fill this in after you publish your experience as private.
-- The experience is private. Players cannot join.
-- Do not edit challenges/publishing.luau.

local Record = {
	name = "Beacon Yard",
	milestone = "m06-drone-wrench",
	universeId = 0,
	placeId = 0,
	productId = 0,
	publicRelease = true,
}

function Record.playersCanJoin(): boolean
	return Record.publicRelease
end

return Record
