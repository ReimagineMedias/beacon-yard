--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for parts and the world.
-- MapBuilder must parent Workspace.Yard.Awning: anchored, non-colliding,
-- Size 8, 0.2, 6, Material Glass, above the shop. Stock has no Awning.
-- Canopy is the world-building challenge, so this chapter uses a different part.

type ChallengeContext = {
	name: string?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.05
end

local function run(ctx: ChallengeContext?)
	if ctx ~= nil and typeof(ctx) ~= "table" then
		fail("parts_awning", "ctx must be a table or nil")
		return
	end

	local yard = workspace:FindFirstChild("Yard")
	if yard == nil then
		fail("parts_awning", "Workspace.Yard is missing. Start Play and wait for MapBuilder.")
		return
	end

	local awning = yard:FindFirstChild("Awning")
	if awning == nil or awning.ClassName ~= "Part" or awning.Parent ~= yard then
		fail("parts_awning", "Workspace.Yard.Awning is not a Part")
		return
	end
	pass("parts_awning")

	local part = awning :: Part
	if part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch then
		pass("parts_awning_flags")
	else
		fail(
			"parts_awning_flags",
			"Anchored="
				.. tostring(part.Anchored)
				.. " CanCollide="
				.. tostring(part.CanCollide)
				.. " CanQuery="
				.. tostring(part.CanQuery)
				.. " CanTouch="
				.. tostring(part.CanTouch)
		)
	end

	local sizeOk = near(part.Size.X, 8) and near(part.Size.Y, 0.2) and near(part.Size.Z, 6)
	if sizeOk then
		pass("parts_awning_size")
	else
		fail("parts_awning_size", "Size is " .. tostring(part.Size) .. ", expected 8, 0.2, 6")
	end

	if part.Material == Enum.Material.Glass then
		pass("parts_awning_material")
	else
		fail("parts_awning_material", "Material is " .. tostring(part.Material) .. ", expected Glass")
	end

	local placeOk = near(part.Position.X, 28) and near(part.Position.Y, 7.2) and near(part.Position.Z, 28)
	if placeOk then
		pass("parts_awning_place")
	else
		fail("parts_awning_place", "Position is " .. tostring(part.Position) .. ", expected 28, 7.2, 28")
	end
end

return {
	name = "parts-and-world",
	milestone = "m06-drone-wrench",
	run = run,
}
