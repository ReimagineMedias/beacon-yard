--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for writing a plugin. Not part of the default suite.
-- Your Yard Ruler plugin must drop a Part named RulerMark halfway between
-- two parts you select, Workspace.RulerA and Workspace.RulerB, and store
-- the distance between them in a RulerDistance attribute. Stock has none
-- of these parts. The test only reads, so run it from the command bar in
-- edit mode, after the plugin has made the mark.

type ChallengeContext = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	name: string?,
}

local function part(name: string): BasePart?
	local found = workspace:FindFirstChild(name)
	if found ~= nil and found:IsA("BasePart") then
		return found
	end
	return nil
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
		expect("plugin_ruler_parts", false, "ctx must be a table or nil")
		return
	end

	local a = part("RulerA")
	local b = part("RulerB")
	local mark = part("RulerMark")
	if a == nil or b == nil or mark == nil then
		expect("plugin_ruler_parts", false, "Workspace needs parts named RulerA, RulerB and RulerMark")
		return
	end
	local distance = (b.Position - a.Position).Magnitude
	if distance < 4 then
		expect("plugin_ruler_parts", false, "RulerA and RulerB are less than 4 studs apart. Spread them out.")
		return
	end
	expect("plugin_ruler_parts", true, "")

	local midpoint = a.Position + (b.Position - a.Position) * 0.5
	if (mark.Position - midpoint).Magnitude < 0.05 then
		expect("plugin_ruler_midpoint", true, "")
	else
		expect(
			"plugin_ruler_midpoint",
			false,
			"RulerMark is at " .. tostring(mark.Position) .. ", expected " .. tostring(midpoint)
		)
	end

	local stored = mark:GetAttribute("RulerDistance")
	if typeof(stored) == "number" and math.abs(stored - distance) < 0.05 then
		expect("plugin_ruler_distance", true, "")
	else
		expect(
			"plugin_ruler_distance",
			false,
			"RulerDistance is " .. tostring(stored) .. ", expected " .. string.format("%.2f", distance)
		)
	end

	if mark.Anchored and not mark.CanCollide then
		expect("plugin_ruler_flags", true, "")
	else
		expect(
			"plugin_ruler_flags",
			false,
			"Anchored=" .. tostring(mark.Anchored) .. " CanCollide=" .. tostring(mark.CanCollide)
		)
	end
end

return {
	name = "studio-plugins",
	milestone = "m06-drone-wrench",
	run = run,
}
