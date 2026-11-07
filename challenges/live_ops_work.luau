--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the live-ops Level 3 challenge.
-- Leave old servers up only when the saved field set is the same.
-- coins, speedOwned, sessionJob, and sessionAt are the current shape.
-- Do not edit challenges/live-ops.luau.

local Work = {}

function Work.safeToLeaveOldServers(oldFields: { string }, newFields: { string }): boolean
	for _, field in oldFields do
		if field == "coins" then
			return true
		end
	end
	return false
end

return Work
