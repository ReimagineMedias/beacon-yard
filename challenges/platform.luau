--!strict

-- Starts from m03-coins-count.
-- Level 3 check for the platform chapter.
-- default.project.json must set StarterPlayer camera zoom.
-- Stock leaves the engine defaults, which are not 12 and 80.
-- Does not require Server modules.

local StarterPlayer = game:GetService("StarterPlayer")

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
	return math.abs(a - b) < 0.001
end

local function run(ctx: ChallengeContext?)
	if ctx ~= nil and typeof(ctx) ~= "table" then
		fail("platform_zoom_min", "ctx must be a table or nil")
		return
	end

	local minZoom = StarterPlayer.CameraMinZoomDistance
	if near(minZoom, 12) then
		pass("platform_zoom_min")
	else
		fail("platform_zoom_min", "CameraMinZoomDistance is " .. tostring(minZoom) .. ", expected 12")
	end

	local maxZoom = StarterPlayer.CameraMaxZoomDistance
	if near(maxZoom, 80) then
		pass("platform_zoom_max")
	else
		fail("platform_zoom_max", "CameraMaxZoomDistance is " .. tostring(maxZoom) .. ", expected 80")
	end
end

return {
	name = "platform",
	milestone = "m03-coins-count",
	run = run,
}
