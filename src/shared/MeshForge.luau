--!strict

-- A mesh is a costume on a gameplay part, never a replacement for it.
-- Touch, damage, and prompts stay on the parent BasePart. When your
-- uploaded model is not in ReplicatedStorage.Assets, attach() welds a
-- plain stand-in, shaped roughly like the mesh, to the parent. The visual
-- is massless and unanchored, so the WeldConstraint makes it follow the
-- parent whenever gameplay code sets the parent's CFrame.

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

function MeshForge.attach(parent: BasePart, meshName: MeshName): Instance
	local visual = makeFallback(meshName)
	visual.Material = if meshName == "Drone" then Enum.Material.Metal else Enum.Material.Neon
	return weldToParent(parent, visual)
end

return MeshForge
