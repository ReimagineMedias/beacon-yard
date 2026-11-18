--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the parallel-luau Level 3 challenge.
-- Two planning helpers for a batch of work split across Actors.
-- challenges/parallel-luau.luau calls them. Do not edit that test.
-- phaseFor says whether an operation may run in the parallel phase (after
-- task.desynchronize) or must wait for the serial phase. The facts are on the
-- Parallel Luau page and in each API's Thread Safety line.
-- splitIntoBatches shares a count of jobs across a number of actors.

local Work = {}

function Work.phaseFor(operation: string): "parallel" | "serial"
	if operation == "require" then
		return "serial"
	end
	return "parallel"
end

-- One entry per actor. The entries add up to count and differ by at most 1.
function Work.splitIntoBatches(count: number, actors: number): { number }
	local batches: { number } = {}
	local each = math.floor(count / actors)
	for _ = 1, actors do
		table.insert(batches, each)
	end
	return batches
end

return Work
