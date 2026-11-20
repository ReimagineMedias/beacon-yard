--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for building by hand. Not part of the default suite.
-- Everything it checks is built by hand in Studio and saved in the place
-- file, not in src/: a grass hill outside the west wall, no terrain inside
-- the yard, and an arch made with Negate and Union named Workspace.YardArch.
-- Stock has no terrain and no arch. It only reads, so it runs from the
-- command bar in edit mode or during Play.

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

-- Counts voxels of one material (or of any non-air material when `material`
-- is nil) whose occupancy is at least half full.
local function countVoxels(min: Vector3, max: Vector3, material: Enum.Material?): number
	local region = Region3.new(min, max):ExpandToGrid(4)
	local materials, occupancies = workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	local count = 0
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				local m = materials[x][y][z]
				local full = occupancies[x][y][z] >= 0.5
				if full and m ~= Enum.Material.Air and (material == nil or m == material) then
					count += 1
				end
			end
		end
	end
	return count
end

local function run(ctx: ChallengeContext?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if ctx ~= nil and typeof(ctx) ~= "table" then
		expect("building_hill", false, "ctx must be a table or nil")
		return
	end

	-- West of the yard: the base ends at x = -48, so start at -52.
	local grass = countVoxels(Vector3.new(-84, -8, -40), Vector3.new(-52, 32, 40), Enum.Material.Grass)
	if grass >= 20 then
		expect("building_hill", true, "")
	else
		expect(
			"building_hill",
			false,
			"found " .. tostring(grass) .. " grass voxels west of the yard, expected at least 20"
		)
	end

	-- Inside the walls, above the floor, there must be no terrain at all.
	local inside = countVoxels(Vector3.new(-44, 4, -44), Vector3.new(44, 12, 44), nil)
	if inside == 0 then
		expect("building_yard_clear", true, "")
	else
		expect(
			"building_yard_clear",
			false,
			tostring(inside) .. " terrain voxels are inside the yard. Keep the play area clear."
		)
	end

	local arch = workspace:FindFirstChild("YardArch")
	if arch == nil or not arch:IsA("UnionOperation") then
		expect("building_arch", false, "Workspace.YardArch is missing or is not a Union")
		return
	end
	expect("building_arch", true, "")

	local union = arch :: UnionOperation
	if union.Anchored then
		expect("building_arch_anchored", true, "")
	else
		expect("building_arch_anchored", false, "YardArch is not anchored, so it falls when Play starts")
	end
end

return {
	name = "building-in-studio",
	milestone = "m06-drone-wrench",
	run = run,
}
