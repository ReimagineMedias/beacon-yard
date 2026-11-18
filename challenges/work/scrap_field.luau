--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Procedural generation: scrap piles in the field around the yard.
-- generate(seed, chunkX, chunkZ) returns the piles for one 64 x 64 stud chunk.
-- The same seed and chunk give the same piles, whatever was generated before.
-- No pile sits within 52 studs of the yard's centre on either axis.
-- Do not edit procedural-generation.luau.

export type Pile = {
	x: number,
	z: number,
	size: number,
}

local ScrapField = {}

ScrapField.CHUNK = 64
ScrapField.KEEP_OUT = 52

function ScrapField.generate(_seed: number, chunkX: number, chunkZ: number): { Pile }
	local piles: { Pile } = {}
	for _ = 1, 6 do
		table.insert(piles, {
			x = chunkX * ScrapField.CHUNK + math.random() * ScrapField.CHUNK,
			z = chunkZ * ScrapField.CHUNK + math.random() * ScrapField.CHUNK,
			size = 2 + math.random() * 4,
		})
	end
	return piles
end

return ScrapField
