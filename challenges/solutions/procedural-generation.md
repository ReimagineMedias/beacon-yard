# Procedural generation level 3: a seeded scrap field

Starts from `m06-drone-wrench`.

The check is `challenges/procedural-generation.luau`. It is not part of the default suite. You edit `challenges/work/scrap_field.luau`, not the test. It reads no services, so it runs from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["procedural-generation"]).run(nil)
```

The test asks five things of `generate(seed, chunkX, chunkZ)`:

- `field_deterministic`: the same seed and chunk give the same piles, even after other chunks were generated in between. The stock file uses `math.random`, which has hidden state, so it fails.
- `field_seeded`: seeds 7 and 8 give different fields.
- `field_keep_out`: no pile lies within 52 studs of the centre on both axes. The walls end at 46; the margin is 6.
- `field_in_chunk`: every pile lies inside the 64-stud chunk that made it.
- `field_density`: the field is not empty, no chunk holds more than 48 piles, and sizes stay between 1 and 8.

## Sketch

A hash replaces `math.random`. It has no state: the same seed, cell and salt always give the same number. Value noise built on the same hash sets how dense each part of the field is, so piles cluster instead of spreading evenly.

`work/scrap_field.luau`

```lua
export type Pile = {
	x: number,
	z: number,
	size: number,
}

local ScrapField = {}

ScrapField.CHUNK = 64
ScrapField.KEEP_OUT = 52

local CELL = 8

-- Same inputs, same number in [0, 1). No hidden state, so the order of
-- calls cannot change a chunk.
local function hash(seed: number, x: number, z: number, salt: number): number
	local h = (x * 73856093 + z * 19349663 + seed * 83492791 + salt * 2654435) % 2 ^ 32
	h = bit32.bxor(h, bit32.rshift(h, 16))
	h = (h * 1664525 + 12345) % 2 ^ 32
	h = bit32.bxor(h, bit32.rshift(h, 13))
	h = (h * 1664525 + 12345) % 2 ^ 32
	h = bit32.bxor(h, bit32.rshift(h, 16))
	return h / 2 ^ 32
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- Value noise: a random height at each whole-number corner, blended smoothly in between.
local function valueNoise(seed: number, x: number, z: number): number
	local x0, z0 = math.floor(x), math.floor(z)
	local tx, tz = smooth(x - x0), smooth(z - z0)
	local a = hash(seed, x0, z0, 1)
	local b = hash(seed, x0 + 1, z0, 1)
	local c = hash(seed, x0, z0 + 1, 1)
	local d = hash(seed, x0 + 1, z0 + 1, 1)
	local near = a + (b - a) * tx
	local far = c + (d - c) * tx
	return near + (far - near) * tz
end

function ScrapField.generate(seed: number, chunkX: number, chunkZ: number): { Pile }
	local piles: { Pile } = {}
	local cells = ScrapField.CHUNK // CELL
	for i = 0, cells - 1 do
		for j = 0, cells - 1 do
			local cellX = chunkX * cells + i
			local cellZ = chunkZ * cells + j
			local density = valueNoise(seed, cellX / 4, cellZ / 4)
			if hash(seed, cellX, cellZ, 2) < density * 0.45 then
				local x = cellX * CELL + hash(seed, cellX, cellZ, 3) * CELL
				local z = cellZ * CELL + hash(seed, cellX, cellZ, 4) * CELL
				if math.max(math.abs(x), math.abs(z)) >= ScrapField.KEEP_OUT then
					table.insert(piles, { x = x, z = z, size = 2 + hash(seed, cellX, cellZ, 5) * 4 })
				end
			end
		end
	end
	return piles
end

return ScrapField
```

Each chunk is 8 x 8 cells of 8 studs. A cell gets a pile when its own hash is below its noise density times 0.45. Across 50 seeds and 64 chunks this gives about 14 piles per chunk and at most 32. Chunk (0, 0) overlaps the yard, so the keep-out test drops most of its cells.

To see the field, call `generate` for chunks -3 to 2 in `MapBuilder` after the walls and add one anchored part per pile. That is the build-along in the lesson, not part of this test.
