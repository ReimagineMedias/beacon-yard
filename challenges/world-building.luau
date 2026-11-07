--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the world-building canopy.
-- Run this from the server script's require cache, the same rule as
-- tests/README.md. The command bar has a different cache.
-- This file is not part of the default suite.

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function expect(name: string, ok: boolean, reason: string)
	if ok then
		pass(name)
	else
		fail(name, reason)
	end
end

type ChallengeContext = {
	expect: ((string, boolean, string) -> ())?,
}

local function run(ctx: ChallengeContext?)
	local check = if ctx and ctx.expect then ctx.expect else expect
	local yard = workspace:FindFirstChild("Yard")
	local canopy = yard and yard:FindFirstChild("Canopy")
	if canopy == nil or not canopy:IsA("BasePart") then
		check("canopy_present", false, "Workspace.Yard.Canopy is missing")
		check("canopy_size", false, "no canopy")
		check("canopy_place", false, "no canopy")
		check("canopy_flags", false, "no canopy")
		return
	end

	check("canopy_present", canopy.Parent == yard, "Canopy is not a direct child of Yard")

	local size = canopy.Size
	local sizeOk = math.abs(size.X - 20) <= 0.05 and math.abs(size.Y - 1) <= 0.05 and math.abs(size.Z - 20) <= 0.05
	check("canopy_size", sizeOk, string.format("size %s, wanted 20, 1, 20", tostring(size)))

	local position = canopy.Position
	local placeOk = math.abs(position.X) <= 1 and math.abs(position.Z) <= 1 and position.Y >= 12
	check("canopy_place", placeOk, string.format("position %s", tostring(position)))

	check(
		"canopy_flags",
		canopy.Anchored and not canopy.CanCollide,
		string.format("anchored=%s canCollide=%s", tostring(canopy.Anchored), tostring(canopy.CanCollide))
	)
end

return {
	name = "world-building canopy",
	milestone = "m06-drone-wrench",
	run = run,
}
