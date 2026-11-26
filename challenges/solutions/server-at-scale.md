# A 50-player server, Level 3: a frame budget and parallel-safe sensing

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/frame_budget.luau`. The check is `challenges/server-at-scale.luau`; run it from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["server-at-scale"]).run(nil)
```

What the stock file gets wrong:

- `percentile` returns the average. Twenty CrawlerService frames of mostly 1 ms with two slow ones (6 and 9 ms) average 1.65 ms and look fine; the 95th percentile is 6 ms, which is what players feel as a hitch.
- `report` is empty, so nothing is ever over budget. A system with no budget line should count as over: every system needs one.
- `sense` measures in 3D, counts dead players, and breaks ties by list order. On Actors, each batch may see players in a different order, so two equally near players give different answers in parallel and in serial.
- `splitBatches` puts every crawler in one batch, which is serial with extra steps.

Nearest rank: sort a copy (`table.clone`), take rank `ceil(p / 100 * n)`. For 20 samples, p95 is rank 19.

```lua
local FrameBudget = {}

export type SystemLine = { name: string, p50: number, p95: number, budget: number, over: boolean }
export type Player = { id: number, position: Vector3, alive: boolean }
export type Crawler = { id: number, position: Vector3 }
export type Sensed = { target: number?, distance: number? }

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

function FrameBudget.report(samples: { [string]: { number } }, budgets: { [string]: number }): { SystemLine }
	local lines: { SystemLine } = {}
	for name, list in samples do
		if #list > 0 then
			local p95 = FrameBudget.percentile(list, 95)
			local budget = budgets[name]
			table.insert(lines, {
				name = name,
				p50 = FrameBudget.percentile(list, 50),
				p95 = p95,
				budget = budget or 0,
				over = budget == nil or p95 > budget,
			})
		end
	end
	table.sort(lines, function(a, b)
		if a.p95 ~= b.p95 then
			return a.p95 > b.p95
		end
		return a.name < b.name
	end)
	return lines
end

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
```

On a real server, each batch runs on its own Actor in the parallel phase (`task.desynchronize`), writes into a local `partial` table, and the merge into shared state happens after `task.synchronize`. A deterministic tie-break is what makes the merged answer identical to the serial one.

Passes: `p50`, `p95`, `p100`, `p_empty`, `p_no_sort`, `report_rows`, `report_order`, `report_over`, `report_ok`, `report_no_budget`, `sense_flat`, `sense_tie`, `sense_dead`, `sense_none`, `split_even`, `split_remainder`, `split_few`, `split_none`, `parallel_matches`.
