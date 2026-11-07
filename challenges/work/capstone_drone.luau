--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: a second drone tag.
-- The wrench ray must include the new tag or those swings miss.
-- Health uses max health minus damage times hits. 100 and 34 are the yard numbers.
-- Do not edit capstone_drone.luau.

local Drone = {}

function Drone.rayHits(includeTags: { string }, partTag: string): boolean
	for _, tag in includeTags do
		if tag == "Drone" and partTag == "Drone" then
			return true
		end
	end
	return false
end

function Drone.healthAfter(maxHealth: number, damage: number, hits: number): number
	return maxHealth - damage
end

return Drone
