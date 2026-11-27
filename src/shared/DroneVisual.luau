--!strict

-- The drone's body: a root part with your uploaded drone model (or a
-- MeshForge stand-in) attached, a stun Highlight and a health bar. The
-- server has no drone part (a drone is a table in DroneService); each
-- client builds this body itself (DroneClient) and moves it from the
-- packed drone stream.

local AssetModels = require(script.Parent.AssetModels)
local MeshForge = require(script.Parent.MeshForge)

export type Body = {
	model: Model,
	root: BasePart,
	highlight: Highlight,
	healthBar: Frame,
}

local BASE_COLOR = Color3.fromRGB(64, 92, 84)

local DroneVisual = {}

DroneVisual.ROOT_SIZE = Vector3.new(3, 1.5, 3)

-- The attribute on ReplicatedStorage.DroneState that holds a drone's
-- health: "Health" for drone 1, "Health2" and "Health3" for the others.
-- The server writes it and the client reads it, so both use this name.
function DroneVisual.healthAttribute(id: number): string
	return if id == 1 then "Health" else "Health" .. id
end

local function attachUploaded(parent: BasePart): boolean
	local template = AssetModels.template("Drone")
	if template == nil then
		return false
	end
	local visual = template:Clone()
	visual.Name = "MeshVisual"
	visual.Parent = parent
	local primary = visual.PrimaryPart
	if primary == nil then
		local found = visual:FindFirstChildWhichIsA("BasePart", true)
		if found ~= nil and found:IsA("BasePart") then
			primary = found
		end
	end
	if primary == nil then
		visual:Destroy()
		return false
	end
	local delta = parent.CFrame * primary.CFrame:Inverse()
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = delta * descendant.CFrame
		end
	end
	-- Rotors hang on Motor6D joints so RotorClient can spin them. A weld to
	-- the root would hold them still, so only the other parts are welded,
	-- and nothing is anchored: the anchored root carries the whole rig.
	local driven: { [BasePart]: boolean } = {}
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Motor6D") and descendant.Part1 ~= nil then
			driven[descendant.Part1] = true
		end
	end
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			if not driven[descendant] then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = parent
				weld.Part1 = descendant
				weld.Parent = descendant
			end
		end
	end
	return true
end

-- Builds an unparented drone body at pivot. The caller tags it, sets its
-- attributes and parents it.
function DroneVisual.build(pivot: CFrame): Body
	local model = Instance.new("Model")
	model.Name = "Drone"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = DroneVisual.ROOT_SIZE
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Color = BASE_COLOR
	root.Material = Enum.Material.SmoothPlastic
	root.Parent = model
	model.PrimaryPart = root
	model:PivotTo(pivot)

	if attachUploaded(root) then
		root.Transparency = 1
	else
		MeshForge.attach(root, "Drone")
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "StunHighlight"
	highlight.Adornee = model
	highlight.FillTransparency = 1
	highlight.OutlineColor = Color3.fromRGB(255, 244, 214)
	highlight.OutlineTransparency = 0
	highlight.Enabled = false
	highlight.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Health"
	billboard.Size = UDim2.fromOffset(84, 10)
	billboard.StudsOffset = Vector3.new(0, 2.4, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Parent = root

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(20, 16, 16)
	back.BorderSizePixel = 0
	back.Parent = billboard

	local healthBar = Instance.new("Frame")
	healthBar.Name = "Fill"
	healthBar.Size = UDim2.fromScale(1, 1)
	healthBar.BackgroundColor3 = Color3.fromRGB(214, 72, 58)
	healthBar.BorderSizePixel = 0
	healthBar.Parent = back

	return { model = model, root = root, highlight = highlight, healthBar = healthBar }
end

-- Every part's own colour, so a stun flash can put them back.
function DroneVisual.colors(model: Model): { [BasePart]: Color3 }
	local colors: { [BasePart]: Color3 } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			colors[descendant] = descendant.Color
		end
	end
	return colors
end

-- Flashes white while stunned and sizes the health bar.
function DroneVisual.paint(body: Body, colors: { [BasePart]: Color3 }, stunned: boolean, healthRatio: number)
	for part, color in colors do
		if part.Parent then
			local nextColor = if stunned then Color3.new(1, 1, 1) else color
			if part.Color ~= nextColor then
				part.Color = nextColor
			end
		end
	end
	if body.highlight.Parent then
		body.highlight.Enabled = stunned
	end
	body.healthBar.Size = UDim2.fromScale(math.clamp(healthRatio, 0, 1), 1)
end

return DroneVisual
