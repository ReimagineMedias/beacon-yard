--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the Studio tour.
-- MapBuilder must parent Workspace.Yard.TourMarker. Stock does not.
-- The test only reads. It does not insert a part.
-- A command-bar part is gone after Stop and is not rebuilt on the next Play.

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
		fail("studio_tour_marker", "ctx must be a table or nil")
		return
	end

	local yard = workspace:FindFirstChild("Yard")
	if yard == nil then
		fail("studio_tour_marker", "Workspace.Yard is missing. Start Play and wait for MapBuilder.")
		return
	end

	local marker = yard:FindFirstChild("TourMarker")
	if marker == nil or marker.ClassName ~= "Part" or marker.Parent ~= yard then
		fail("studio_tour_marker", "Workspace.Yard.TourMarker is not a Part")
		return
	end
	pass("studio_tour_marker")

	local part = marker :: Part
	if part.Anchored and not part.CanCollide then
		pass("studio_tour_marker_flags")
	else
		fail(
			"studio_tour_marker_flags",
			"Anchored=" .. tostring(part.Anchored) .. " CanCollide=" .. tostring(part.CanCollide)
		)
	end

	local sizeOk = near(part.Size.X, 4) and near(part.Size.Y, 1) and near(part.Size.Z, 4)
	if sizeOk then
		pass("studio_tour_marker_size")
	else
		fail("studio_tour_marker_size", "Size is " .. tostring(part.Size) .. ", expected 4, 1, 4")
	end

	local placeOk = near(part.Position.X, 36) and near(part.Position.Y, 8) and near(part.Position.Z, -36)
	if placeOk then
		pass("studio_tour_marker_place")
	else
		fail("studio_tour_marker_place", "Position is " .. tostring(part.Position) .. ", expected 36, 8, -36")
	end
end

return {
	name = "studio-tour",
	milestone = "m06-drone-wrench",
	run = run,
}
