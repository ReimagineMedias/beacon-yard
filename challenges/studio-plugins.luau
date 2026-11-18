--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for writing a plugin. Not part of the default suite.
-- Your Yard Ruler plugin must drop a Part named RulerMark halfway between
-- two parts you select, Workspace.RulerA and Workspace.RulerB, and store
-- the distance between them in a RulerDistance attribute. Stock has none
-- of these parts. The test only reads, so run it from the command bar in
-- edit mode, after the plugin has made the mark.

type ChallengeContext = {
	name: string?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function part(name: string): BasePart?
	local found = workspace:FindFirstChild(name)
	if found ~= nil and found:IsA("BasePart") then
		return found
	end
	return nil
end

local function run(ctx: ChallengeContext?)
	if ctx ~= nil and typeof(ctx) ~= "table" then
		fail("plugin_ruler_parts", "ctx must be a table or nil")
		return
	end

	local a = part("RulerA")
	local b = part("RulerB")
	local mark = part("RulerMark")
	if a == nil or b == nil or mark == nil then
		fail("plugin_ruler_parts", "Workspace needs parts named RulerA, RulerB and RulerMark")
		return
	end
	local distance = (b.Position - a.Position).Magnitude
	if distance < 4 then
		fail("plugin_ruler_parts", "RulerA and RulerB are less than 4 studs apart. Spread them out.")
		return
	end
	pass("plugin_ruler_parts")

	local midpoint = a.Position + (b.Position - a.Position) * 0.5
	if (mark.Position - midpoint).Magnitude < 0.05 then
		pass("plugin_ruler_midpoint")
	else
		fail(
			"plugin_ruler_midpoint",
			"RulerMark is at " .. tostring(mark.Position) .. ", expected " .. tostring(midpoint)
		)
	end

	local stored = mark:GetAttribute("RulerDistance")
	if typeof(stored) == "number" and math.abs(stored - distance) < 0.05 then
		pass("plugin_ruler_distance")
	else
		fail(
			"plugin_ruler_distance",
			"RulerDistance is " .. tostring(stored) .. ", expected " .. string.format("%.2f", distance)
		)
	end

	if mark.Anchored and not mark.CanCollide then
		pass("plugin_ruler_flags")
	else
		fail(
			"plugin_ruler_flags",
			"Anchored=" .. tostring(mark.Anchored) .. " CanCollide=" .. tostring(mark.CanCollide)
		)
	end
end

return {
	name = "studio-plugins",
	milestone = "m06-drone-wrench",
	run = run,
}
