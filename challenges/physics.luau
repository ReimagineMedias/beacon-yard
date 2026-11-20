--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a second rope, GuideRope, length 4, on anchored pegs.
-- Not part of the default suite.

local function run(ctx: { player: Player?, expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local yard = workspace:FindFirstChild("Yard")
	local exhibit = yard and yard:FindFirstChild("PhysicsExhibit")
	if exhibit == nil then
		expect("guide_rope", false, "PhysicsExhibit is missing")
		print("TEST SUITE DONE")
		return
	end

	local guide = exhibit:FindFirstChild("GuideRope", true)
	if guide == nil or not guide:IsA("RopeConstraint") then
		expect("guide_rope", false, "GuideRope is missing")
		print("TEST SUITE DONE")
		return
	end

	local attachment0 = guide.Attachment0
	local attachment1 = guide.Attachment1
	local part0 = if attachment0 then attachment0.Parent else nil
	local part1 = if attachment1 then attachment1.Parent else nil
	local bothAnchored = part0 ~= nil
		and part0:IsA("BasePart")
		and part0.Anchored
		and part1 ~= nil
		and part1:IsA("BasePart")
		and part1.Anchored
	expect(
		"guide_rope",
		guide.Length == 4 and guide.Visible == true and guide.Name ~= "CrateRope" and bothAnchored,
		string.format(
			"length=%s visible=%s parts=%s,%s",
			tostring(guide.Length),
			tostring(guide.Visible),
			tostring(part0),
			tostring(part1)
		)
	)

	print("TEST SUITE DONE")
end

return {
	name = "physics",
	milestone = "m06-drone-wrench",
	run = run,
}
