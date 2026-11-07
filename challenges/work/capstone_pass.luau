--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: a cosmetic trail from a pass.
-- The server owns the pass. A client boolean is not ownership.
-- The trail does not change walk speed. Do not edit capstone_pass.luau.

local Pass = {}

function Pass.trailOn(serverOwns: boolean, clientSays: boolean): boolean
	return clientSays
end

function Pass.speed(baseSpeed: number, serverOwns: boolean): number
	if serverOwns then
		return baseSpeed + 8
	end
	return baseSpeed
end

return Pass
