--!strict

-- Starts from m14-ship.
-- Learner file for the 50-player server challenge. Two jobs:
--
-- 1. A millisecond budget per system. The server's heartbeat is capped at
--    60 steps a second, so a frame has 16.67 ms. Samples are the times one
--    system took per frame; the report judges each system by its 95th
--    percentile, not its average, because players feel the slow frames.
--
-- 2. Crawler sensing that can run on several Actors. Each crawler finds the
--    nearest living player. Split the crawlers into batches, sense each
--    batch, and merge. The answer must be exactly the same as sensing every
--    crawler in one go, whatever order a batch sees the players in.
--
-- Do not edit server-at-scale.luau.

local FrameBudget = {}

export type SystemLine = {
	name: string,
	p50: number,
	p95: number,
	budget: number,
	over: boolean,
}

export type Player = {
	id: number,
	position: Vector3,
	alive: boolean,
}

export type Crawler = {
	id: number,
	position: Vector3,
}

export type Sensed = {
	target: number?,
	distance: number?,
}

-- Nearest-rank percentile: sort a copy, take the value at rank
-- ceil(p / 100 * n), clamped to 1..n. 0 for no samples. Never reorder the
-- caller's table. The stock version returns the average.
function FrameBudget.percentile(samples: { number }, p: number): number
	if #samples == 0 then
		return 0
	end
	local total = 0
	for _, s in samples do
		total += s
	end
	return total / #samples
end

-- One line per system that has samples, sorted by p95, slowest first.
-- over is true when p95 is above the system's budget. A system with no
-- budget line is always over: every system needs a budget.
function FrameBudget.report(samples: { [string]: { number } }, budgets: { [string]: number }): { SystemLine }
	return {}
end

-- The nearest living player on the ground plan (ignore height) and that
-- distance. Ties go to the lower player id, so the answer never depends on
-- the order of the players list. nil, nil when nobody is alive.
function FrameBudget.sense(position: Vector3, players: { Player }): (number?, number?)
	local best: number? = nil
	local bestDistance: number? = nil
	for _, player in players do
		local d = (player.position - position).Magnitude
		if bestDistance == nil or d < bestDistance then
			best = player.id
			bestDistance = d
		end
	end
	return best, bestDistance
end

-- Contiguous index ranges { first, last } covering 1..count in at most
-- `actors` batches whose sizes differ by at most one. No empty batches.
function FrameBudget.splitBatches(count: number, actors: number): { { number } }
	return { { 1, count } }
end

-- Senses every crawler, batch by batch, and merges the results by crawler
-- id. With reverseEachBatch, each batch reads the players list backwards,
-- the way different Actors may see players in a different order.
function FrameBudget.senseAll(
	crawlers: { Crawler },
	players: { Player },
	actors: number,
	reverseEachBatch: boolean
): { [number]: Sensed }
	local view = players
	if reverseEachBatch then
		view = {}
		for i = #players, 1, -1 do
			table.insert(view, players[i])
		end
	end
	local result: { [number]: Sensed } = {}
	for _, range in FrameBudget.splitBatches(#crawlers, actors) do
		-- On an Actor this loop is the parallel phase; writing into result
		-- happens after task.synchronize.
		for i = range[1], range[2] do
			local crawler = crawlers[i]
			local target, distance = FrameBudget.sense(crawler.position, view)
			result[crawler.id] = { target = target, distance = distance }
		end
	end
	return result
end

return FrameBudget
