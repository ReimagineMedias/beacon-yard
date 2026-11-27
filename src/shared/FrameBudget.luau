--!strict

-- The finished version of the 50-player server challenge module (see
-- challenges/work/frame_budget.luau), now used by the game. Two jobs:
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
-- The Frame line is the server's own work per frame, not the time between
-- frames (frameSample). At a 60 Hz cap the time between frames is about
-- 16.7 ms even on an idle server, so it says nothing about the code.
--
-- LoadHarness reports with report. CrawlerService splits its crawlers with
-- splitBatches and the SenseWorker Actors call sense.

local FrameBudget = {}

export type SystemLine = {
	name: string,
	p50: number,
	p95: number,
	budget: number,
	over: boolean,
	-- True for a line that is shown but has no budget and is never over.
	info: boolean?,
	-- A short remark the harness prints after the line.
	note: string?,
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
-- caller's table.
function FrameBudget.percentile(samples: { number }, p: number): number
	local n = #samples
	if n == 0 then
		return 0
	end
	local sorted = table.clone(samples)
	table.sort(sorted)
	local rank = math.clamp(math.ceil(p / 100 * n), 1, n)
	return sorted[rank]
end

-- The Frame sample for one Heartbeat, in milliseconds, and whether it is
-- only the interval. serverSeconds is Stats.HeartbeatTime, the server's
-- task scheduler time for the frame; nil (or not a number) when it could
-- not be read, and then the sample is dt, the time since the last frame.
function FrameBudget.frameSample(serverSeconds: number?, dt: number): (number, boolean)
	if serverSeconds ~= nil and serverSeconds == serverSeconds and serverSeconds >= 0 then
		return serverSeconds * 1000, false
	end
	return dt * 1000, true
end

-- One line per system that has samples, sorted by p95, slowest first.
-- over is true when p95 is above the system's budget. A system with no
-- budget line is always over: every system needs a budget. A system named
-- in `informational` is the exception: it has no budget, is never over,
-- and sorts after the others (the frame interval is shown that way).
function FrameBudget.report(
	samples: { [string]: { number } },
	budgets: { [string]: number },
	informational: { [string]: boolean }?
): { SystemLine }
	local lines: { SystemLine } = {}
	for name, list in samples do
		if #list > 0 then
			local p95 = FrameBudget.percentile(list, 95)
			local budget = budgets[name]
			local info = informational ~= nil and informational[name] == true
			table.insert(lines, {
				name = name,
				p50 = FrameBudget.percentile(list, 50),
				p95 = p95,
				budget = if info then 0 else budget or 0,
				over = not info and (budget == nil or p95 > budget),
				info = if info then true else nil,
			})
		end
	end
	table.sort(lines, function(a, b)
		if (a.info == true) ~= (b.info == true) then
			return b.info == true
		end
		if a.p95 ~= b.p95 then
			return a.p95 > b.p95
		end
		return a.name < b.name
	end)
	return lines
end

-- The nearest living player on the ground plan (ignore height) and that
-- distance. Ties go to the lower player id, so the answer never depends on
-- the order of the players list. nil, nil when nobody is alive.
function FrameBudget.sense(position: Vector3, players: { Player }): (number?, number?)
	local best: number? = nil
	local bestDistance: number? = nil
	for _, player in players do
		if player.alive then
			local dx, dz = player.position.X - position.X, player.position.Z - position.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if bestDistance == nil or d < bestDistance or (d == bestDistance and player.id < (best :: number)) then
				best = player.id
				bestDistance = d
			end
		end
	end
	return best, bestDistance
end

-- Contiguous index ranges { first, last } covering 1..count in at most
-- `actors` batches whose sizes differ by at most one. No empty batches.
function FrameBudget.splitBatches(count: number, actors: number): { { number } }
	local batches: { { number } } = {}
	local n = math.min(count, actors)
	if n <= 0 then
		return batches
	end
	local each = math.floor(count / n)
	local extra = count - each * n
	local first = 1
	for i = 1, n do
		local size = if i <= extra then each + 1 else each
		table.insert(batches, { first, first + size - 1 })
		first += size
	end
	return batches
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
		-- On an Actor, this loop runs in the parallel phase; the merge below
		-- happens after task.synchronize.
		local partial: { [number]: Sensed } = {}
		for i = range[1], range[2] do
			local crawler = crawlers[i]
			local target, distance = FrameBudget.sense(crawler.position, view)
			partial[crawler.id] = { target = target, distance = distance }
		end
		for id, sensed in partial do
			result[id] = sensed
		end
	end
	return result
end

return FrameBudget
