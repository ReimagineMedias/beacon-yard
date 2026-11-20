--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the Studio tour.
-- MapBuilder must parent Workspace.Yard.TourMarker. Stock does not.
-- The test only reads. It does not insert a part.
-- A command-bar part is gone after Stop and is not rebuilt on the next Play.

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.05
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
		expect("studio_tour_marker", false, "ctx must be a table or nil")
		return
	end

	local yard = workspace:FindFirstChild("Yard")
	if yard == nil then
		expect("studio_tour_marker", false, "Workspace.Yard is missing. Start Play and wait for MapBuilder.")
		return
	end

	local marker = yard:FindFirstChild("TourMarker")
	if marker == nil or marker.ClassName ~= "Part" or marker.Parent ~= yard then
		expect("studio_tour_marker", false, "Workspace.Yard.TourMarker is not a Part")
		return
	end
	expect("studio_tour_marker", true, "")

	local part = marker :: Part
	if part.Anchored and not part.CanCollide then
		expect("studio_tour_marker_flags", true, "")
	else
		expect(
			"studio_tour_marker_flags",
			false,
			"Anchored=" .. tostring(part.Anchored) .. " CanCollide=" .. tostring(part.CanCollide)
		)
	end

	local sizeOk = near(part.Size.X, 4) and near(part.Size.Y, 1) and near(part.Size.Z, 4)
	if sizeOk then
		expect("studio_tour_marker_size", true, "")
	else
		expect("studio_tour_marker_size", false, "Size is " .. tostring(part.Size) .. ", expected 4, 1, 4")
	end

	local placeOk = near(part.Position.X, 36) and near(part.Position.Y, 8) and near(part.Position.Z, -36)
	if placeOk then
		expect("studio_tour_marker_place", true, "")
	else
		expect("studio_tour_marker_place", false, "Position is " .. tostring(part.Position) .. ", expected 36, 8, -36")
	end
end

return {
	name = "studio-tour",
	milestone = "m06-drone-wrench",
	run = run,
}
