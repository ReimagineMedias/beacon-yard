--!strict

-- Starts from m03-coins-count (used in m0-orientation/setup-3 once Rojo is connected).
-- Level 3 check for default.project.json place data.
-- default.project.json must set StarterPlayer camera zoom.
-- Stock leaves the engine defaults, which are not 12 and 80.
-- Does not require Server modules.

local StarterPlayer = game:GetService("StarterPlayer")

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.001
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
		expect("platform_zoom_min", false, "ctx must be a table or nil")
		return
	end

	local minZoom = StarterPlayer.CameraMinZoomDistance
	if near(minZoom, 12) then
		expect("platform_zoom_min", true, "")
	else
		expect("platform_zoom_min", false, "CameraMinZoomDistance is " .. tostring(minZoom) .. ", expected 12")
	end

	local maxZoom = StarterPlayer.CameraMaxZoomDistance
	if near(maxZoom, 80) then
		expect("platform_zoom_max", true, "")
	else
		expect("platform_zoom_max", false, "CameraMaxZoomDistance is " .. tostring(maxZoom) .. ", expected 80")
	end
end

return {
	name = "platform",
	milestone = "m03-coins-count",
	run = run,
}
