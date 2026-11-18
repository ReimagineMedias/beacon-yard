--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a seeded scrap field around the yard, generated in chunks.
-- Not part of the default suite. It reads only work/scrap_field.luau, so it
-- runs from the command bar in Edit or Play.

type Pile = {
	x: number,
	z: number,
	size: number,
}

local ScrapField = require(script.Parent:WaitForChild("work"):WaitForChild("scrap_field")) :: {
	generate: (seed: number, chunkX: number, chunkZ: number) -> { Pile },
}

-- Fixed here, not read from the learner file: the yard's walls end 46 studs
-- from the centre, plus a 6 stud margin, and a chunk is 64 studs.
local KEEP_OUT = 52
local CHUNK = 64

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function key(piles: { Pile }): string
	local parts = {}
	for _, pile in piles do
		table.insert(parts, string.format("%.3f,%.3f,%.3f", pile.x, pile.z, pile.size))
	end
	return table.concat(parts, ";")
end

local function run(ctx: ChallengeCtx?)
	local first = key(ScrapField.generate(7, 2, -1))
	ScrapField.generate(7, 0, 0)
	ScrapField.generate(9, 5, 5)
	local again = key(ScrapField.generate(7, 2, -1))
	expect(ctx, "field_deterministic", first == again, "seed 7, chunk (2, -1) gave different piles on a second call")

	local seven, eight = {}, {}
	local total = 0
	local crowded = 0
	local inside = 0
	local outside = 0
	local badSize = 0
	for chunkX = -3, 2 do
		for chunkZ = -3, 2 do
			local piles = ScrapField.generate(7, chunkX, chunkZ)
			table.insert(seven, key(piles))
			table.insert(eight, key(ScrapField.generate(8, chunkX, chunkZ)))
			total += #piles
			if #piles > 48 then
				crowded += 1
			end
			for _, pile in piles do
				if math.max(math.abs(pile.x), math.abs(pile.z)) < KEEP_OUT then
					inside += 1
				end
				local left = chunkX * CHUNK
				local bottom = chunkZ * CHUNK
				if pile.x < left or pile.x >= left + CHUNK or pile.z < bottom or pile.z >= bottom + CHUNK then
					outside += 1
				end
				if pile.size < 1 or pile.size > 8 then
					badSize += 1
				end
			end
		end
	end

	expect(
		ctx,
		"field_seeded",
		table.concat(seven, "|") ~= table.concat(eight, "|"),
		"seeds 7 and 8 gave the same field"
	)
	expect(ctx, "field_keep_out", inside == 0, string.format("%d piles inside the yard's keep-out square", inside))
	expect(ctx, "field_in_chunk", outside == 0, string.format("%d piles outside the chunk that made them", outside))
	expect(
		ctx,
		"field_density",
		total > 0 and crowded == 0 and badSize == 0,
		string.format("total=%d crowded chunks=%d bad sizes=%d", total, crowded, badSize)
	)

	print("TEST SUITE DONE")
end

return {
	name = "procedural-generation",
	milestone = "m06-drone-wrench",
	run = run,
}
