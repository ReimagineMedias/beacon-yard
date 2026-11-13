--!strict

-- Starts from m11-two-places.
-- Learner file for the match-priority challenge. MemoryStoreQueue:AddAsync
-- takes a priority: the queue hands out higher numbers first, and equal
-- numbers in the order they joined. Today every player gets 0, so the
-- queue is first come, first served.
-- Make priority() reward a player who was just bounced out of a failed
-- teleport, so the failure costs them no place in line, and a player who
-- bought the Speed Pass a small head start. challenges/match-priority.luau
-- asserts the numbers. Do not edit match-priority.luau.

local Work = {}

-- Returns the priority to pass to AddAsync. A retry after a failed
-- teleport outranks everything, a pass owner outranks a plain player, and
-- a player who is both takes the higher of the two, not the sum.
function Work.priority(_ownsPass: boolean, _afterFailedTeleport: boolean): number
	return 0
end

return Work
