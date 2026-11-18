--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a pre-upload accessory validator. It builds a good
-- layered jacket, a good rigid hat, and five broken copies in memory, then
-- asks work/accessory_check.luau about each. Nothing is uploaded and no
-- asset id is needed. Not part of the default suite. Runs from the command
-- bar in Edit or Play.

local AccessoryCheck = require(script.Parent:WaitForChild("work"):WaitForChild("accessory_check")) :: {
	problems: (accessory: Instance) -> { string },
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

type Options = {
	accessoryType: Enum.AccessoryType,
	attachment: string,
	layered: boolean,
	material: Enum.Material?,
	transparency: number?,
	script: boolean?,
	extraPart: boolean?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function build(options: Options): Accessory
	local accessory = Instance.new("Accessory")
	accessory.Name = "YardVest"
	accessory.AccessoryType = options.accessoryType
	local handle = Instance.new("MeshPart")
	handle.Name = "Handle"
	handle.Material = options.material or Enum.Material.Plastic
	handle.Transparency = options.transparency or 0
	handle.Parent = accessory
	local attachment = Instance.new("Attachment")
	attachment.Name = options.attachment
	attachment.Parent = handle
	if options.layered then
		Instance.new("WrapLayer").Parent = handle
	end
	if options.script then
		Instance.new("Script").Parent = handle
	end
	if options.extraPart then
		Instance.new("Part").Parent = accessory
	end
	return accessory
end

local function count(options: Options): number
	local accessory = build(options)
	local found = #AccessoryCheck.problems(accessory)
	accessory:Destroy()
	return found
end

local function run(ctx: ChallengeCtx?)
	local jacket = Enum.AccessoryType.Jacket
	local front = "BodyFrontAttachment"

	expect(
		ctx,
		"ugc_good_jacket",
		count({ accessoryType = jacket, attachment = front, layered = true }) == 0,
		"a layered jacket with a WrapLayer and BodyFrontAttachment should have no problems"
	)
	expect(
		ctx,
		"ugc_good_hat",
		count({ accessoryType = Enum.AccessoryType.Hat, attachment = "HatAttachment", layered = false }) == 0,
		"a rigid hat needs no WrapLayer"
	)
	expect(
		ctx,
		"ugc_no_wrap",
		count({ accessoryType = jacket, attachment = front, layered = false }) > 0,
		"a jacket without a WrapLayer passed"
	)
	expect(
		ctx,
		"ugc_wrong_attachment",
		count({ accessoryType = Enum.AccessoryType.Pants, attachment = front, layered = true }) > 0,
		"pants on BodyFrontAttachment passed; bottoms use WaistCenterAttachment"
	)
	expect(
		ctx,
		"ugc_material",
		count({ accessoryType = jacket, attachment = front, layered = true, material = Enum.Material.Neon }) > 0,
		"a Neon handle passed; the Marketplace wants Plastic"
	)
	expect(
		ctx,
		"ugc_transparency",
		count({ accessoryType = jacket, attachment = front, layered = true, transparency = 0.5 }) > 0,
		"a half-transparent handle passed"
	)
	expect(
		ctx,
		"ugc_extras",
		count({ accessoryType = jacket, attachment = front, layered = true, script = true }) > 0
			and count({ accessoryType = jacket, attachment = front, layered = true, extraPart = true }) > 0,
		"a script or an extra part inside the accessory passed"
	)

	print("TEST SUITE DONE")
end

return {
	name = "ugc-avatars",
	milestone = "m06-drone-wrench",
	run = run,
}
