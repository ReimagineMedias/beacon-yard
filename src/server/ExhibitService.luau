--!strict
-- A HingeConstraint is the joint: two Attachments share a pivot and the
-- sign rotates on that axis while the post stays anchored. Push the sign
-- and it swings. The crate sits loose on the base until its RopeConstraint
-- goes tight. The lamp's light and slow particles are visuals only.
-- https://create.roblox.com/docs/en-us/physics/constraints/hinge

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StreamingPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StreamingPlan"))

local ExhibitService = {}
ExhibitService.deps = { "MapBuilder" }

local ROPE_LENGTH = 8
local CRATE_SIZE = Vector3.new(3, 3, 3)
local CRATE_BOTTOM_Y = 0.5

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material,
	anchored: boolean
): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.CFrame = CFrame.new(position)
	item.Color = color
	item.Material = material
	item.Anchored = anchored
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Parent = parent
	return item
end

local function hingeAttachment(parent: BasePart, name: string, position: Vector3): Attachment
	local joint = Instance.new("Attachment")
	joint.Name = name
	-- HingeConstraint rotates around Attachment0's X axis.
	joint.CFrame = CFrame.fromMatrix(position, Vector3.xAxis, Vector3.yAxis)
	joint.Parent = parent
	return joint
end

local function pointAttachment(parent: BasePart, name: string, position: Vector3): Attachment
	local joint = Instance.new("Attachment")
	joint.Name = name
	joint.Position = position
	joint.Parent = parent
	return joint
end

function ExhibitService.start(deps: { MapBuilder: { handles: () -> { yard: Folder } } })
	local yard = deps.MapBuilder.handles().yard
	local previous = yard:FindFirstChild("PhysicsExhibit")
	if previous then
		previous:Destroy()
	end

	local exhibit = Instance.new("Model")
	exhibit.Name = "PhysicsExhibit"
	-- Atomic: the exhibit's ropes and pegs arrive together (m15).
	StreamingPlan.apply(exhibit)

	-- Corner cluster around (-18, 0, -18), outside the coin pads on radius 22.
	-- The sign hangs off the post's outer face so the hinge starts with a gap.
	local post = part(
		exhibit,
		"SignPost",
		Vector3.new(1, 8, 1),
		Vector3.new(-24.5, 4, -15),
		Color3.fromRGB(92, 64, 42),
		Enum.Material.Wood,
		true
	)
	local hingeOnPost = Vector3.new(0.7, 3.2, 0)
	local signSize = Vector3.new(3.6, 2.8, 0.3)
	local signAttach = Vector3.new(-signSize.X / 2, signSize.Y / 2, 0)
	local sign = part(
		exhibit,
		"Sign",
		signSize,
		post.Position + hingeOnPost - signAttach,
		Color3.fromRGB(214, 186, 120),
		Enum.Material.WoodPlanks,
		false
	)
	sign.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.35, 0.05)

	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "Label"
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 40
	signGui.Parent = sign
	local signLabel = Instance.new("TextLabel")
	signLabel.BackgroundTransparency = 1
	signLabel.Size = UDim2.fromScale(1, 1)
	signLabel.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	signLabel.TextSize = 22
	signLabel.TextColor3 = Color3.fromRGB(40, 28, 16)
	signLabel.Text = "PHYSICS\nPush the sign"
	signLabel.Parent = signGui

	local hinge = Instance.new("HingeConstraint")
	hinge.Name = "SignHinge"
	hinge.Attachment0 = hingeAttachment(post, "HingePost", hingeOnPost)
	hinge.Attachment1 = hingeAttachment(sign, "HingeSign", signAttach)
	hinge.ActuatorType = Enum.ActuatorType.None
	hinge.LimitsEnabled = true
	hinge.LowerAngle = -55
	hinge.UpperAngle = 55
	hinge.Restitution = 0.15
	hinge.Parent = post

	local hitch = part(
		exhibit,
		"Hitch",
		Vector3.new(0.8, 8, 0.8),
		Vector3.new(-23, 4, -24),
		Color3.fromRGB(70, 74, 82),
		Enum.Material.Metal,
		true
	)
	local crate = part(
		exhibit,
		"Crate",
		CRATE_SIZE,
		Vector3.new(-19, CRATE_BOTTOM_Y + CRATE_SIZE.Y / 2, -20),
		Color3.fromRGB(166, 112, 64),
		Enum.Material.WoodPlanks,
		false
	)
	crate.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.45, 0.1)

	local rope = Instance.new("RopeConstraint")
	rope.Name = "CrateRope"
	rope.Attachment0 = pointAttachment(hitch, "RopeHitch", Vector3.new(0, hitch.Size.Y / 2, 0))
	rope.Attachment1 = pointAttachment(crate, "RopeCrate", Vector3.new(0, CRATE_SIZE.Y / 2, 0))
	rope.Length = ROPE_LENGTH
	rope.Visible = true
	rope.Thickness = 0.12
	rope.Color = BrickColor.new("Cocoa")
	rope.Parent = hitch

	part(
		exhibit,
		"LampPost",
		Vector3.new(0.45, 4.5, 0.45),
		Vector3.new(-17, 2.25, -16),
		Color3.fromRGB(58, 62, 70),
		Enum.Material.Metal,
		true
	)
	local lamp = part(
		exhibit,
		"Lamp",
		Vector3.new(1.2, 1.2, 1.2),
		Vector3.new(-17, 5.1, -16),
		Color3.fromRGB(255, 196, 120),
		Enum.Material.Neon,
		true
	)
	lamp.CanCollide = false

	local light = Instance.new("PointLight")
	light.Name = "LampLight"
	light.Color = Color3.fromRGB(255, 214, 150)
	light.Brightness = 1.4
	light.Range = 14
	light.Parent = lamp

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "LampMotes"
	motes.Rate = 8
	motes.Lifetime = NumberRange.new(1.4, 2.2)
	motes.Speed = NumberRange.new(0.3, 0.9)
	motes.SpreadAngle = Vector2.new(12, 12)
	motes.LightEmission = 0.45
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Acceleration = Vector3.new(0, 0.4, 0)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Color = ColorSequence.new(Color3.fromRGB(255, 214, 150))
	motes.Parent = lamp

	exhibit.PrimaryPart = post
	exhibit.Parent = yard
end

return ExhibitService
