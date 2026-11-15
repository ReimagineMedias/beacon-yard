--!strict

-- A mesh is a costume on a gameplay part, never a replacement for it.
-- Touch, damage, and prompts stay on the parent BasePart. When your
-- uploaded model is not in ReplicatedStorage.Assets, attach() welds a
-- plain stand-in, shaped roughly like the mesh, to the parent. The visual
-- is massless and unanchored, so the WeldConstraint makes it follow the
-- parent whenever gameplay code sets the parent's CFrame.
--
-- The drone stand-in is a small rig: a body plus four rotor blades, each
-- joined to the body by a Motor6D named Rotor<XX>Motor. That is the same
-- joint layout as the uploaded Drone model, so RotorClient spins either
-- one by setting Motor6D.Transform. Bones would need a skinned mesh, and
-- skin weights can only come from a modelling tool such as Blender, not
-- from a script, so the code-only drone uses Motor6D joints.

local MeshForge = {}

type MeshName = "Coin" | "Crystal" | "Drone"

type FallbackStyle = {
	shape: Enum.PartType,
	size: Vector3,
	color: Color3,
}

local FALLBACK: { [MeshName]: FallbackStyle } = {
	Coin = {
		shape = Enum.PartType.Ball,
		size = Vector3.new(1.6, 1.6, 1.6),
		color = Color3.fromRGB(255, 204, 64),
	},
	Crystal = {
		shape = Enum.PartType.Block,
		size = Vector3.new(2, 5, 2),
		color = Color3.fromRGB(70, 220, 255),
	},
	Drone = {
		shape = Enum.PartType.Block,
		size = Vector3.new(3, 1.2, 2),
		color = Color3.fromRGB(230, 70, 55),
	},
}

local function weldToParent(parent: BasePart, visual: BasePart): BasePart
	visual.Name = "MeshVisual"
	visual.CanCollide = false
	visual.CanTouch = false
	visual.CanQuery = false
	visual.Massless = true
	visual.Anchored = true
	visual.CFrame = parent.CFrame
	visual.Parent = parent

	local weld = Instance.new("WeldConstraint")
	weld.Name = "MeshWeld"
	weld.Part0 = parent
	weld.Part1 = visual
	weld.Parent = visual

	visual.Anchored = false
	return visual
end

local function makeFallback(meshName: MeshName): Part
	local style = FALLBACK[meshName]
	local part = Instance.new("Part")
	part.Shape = style.shape
	part.Size = style.size
	part.Color = style.color
	part.Material = Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- Rotor hubs relative to the body centre, in studs. Front is -Z.
local ROTORS: { [string]: Vector3 } = {
	RotorFL = Vector3.new(1.3, 0.7, -0.9),
	RotorFR = Vector3.new(-1.3, 0.7, -0.9),
	RotorBL = Vector3.new(1.3, 0.7, 0.9),
	RotorBR = Vector3.new(-1.3, 0.7, 0.9),
}

local function addRotors(body: BasePart)
	for name, offset in ROTORS do
		local blade = Instance.new("Part")
		blade.Name = name
		-- A long thin blade, so the spin is easy to see.
		blade.Size = Vector3.new(1.4, 0.08, 0.22)
		blade.Color = Color3.fromRGB(40, 44, 50)
		blade.Material = Enum.Material.Metal
		blade.CanCollide = false
		blade.CanTouch = false
		blade.CanQuery = false
		blade.Massless = true
		blade.Anchored = false
		blade.CFrame = body.CFrame * CFrame.new(offset)
		blade.Parent = body

		local motor = Instance.new("Motor6D")
		motor.Name = name .. "Motor"
		motor.Part0 = body
		motor.Part1 = blade
		motor.C0 = CFrame.new(offset)
		motor.C1 = CFrame.identity
		motor.Parent = body
	end
end

function MeshForge.attach(parent: BasePart, meshName: MeshName): Instance
	local visual = makeFallback(meshName)
	visual.Material = if meshName == "Drone" then Enum.Material.Metal else Enum.Material.Neon
	local body = weldToParent(parent, visual)
	if meshName == "Drone" then
		addRotors(body)
	end
	return body
end

return MeshForge
