--!strict

-- The yard is built when the server starts. Up to m05 it was placed by
-- hand in default.project.json; in code it can use loops (the pad ring)
-- and helpers (signs, lights, motes), and Play still works without an
-- uploaded place or a single asset id. Pads, gates, the spawn, and the
-- prompts stay ordinary anchored parts the server can trust. The beacon
-- visual is your uploaded model on CrystalAnchor when Assets has one, and
-- a MeshForge stand-in otherwise. The anchor remains the gameplay part.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AssetModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AssetModels"))
local MeshForge = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshForge"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local StreamingPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StreamingPlan"))
local ZoneLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ZoneLayout"))
local WorldLook = require(script.Parent.WorldLook)

export type MapHandles = {
	yard: Folder,
	pads: { BasePart },
	beaconPrompt: ProximityPrompt,
	-- The two-player beacon repair (m16): one prompt per lever.
	leverPrompts: { left: ProximityPrompt, right: ProximityPrompt },
	shopPrompt: ProximityPrompt,
	gateLeft: BasePart,
	gateRight: BasePart,
	droneSpawn: BasePart,
	crawlerSpawn: BasePart,
}

local MapBuilder = {}
MapBuilder.deps = { "WorldLook" }

local built: MapHandles? = nil

local DIRT = Color3.fromRGB(42, 40, 38)
local STONE = Color3.fromRGB(62, 66, 74)
local SPAWN_COLOR = Color3.fromRGB(186, 168, 120)
local BEACON_COLOR = Color3.fromRGB(70, 210, 230)
local PAD_COLOR = Color3.fromRGB(214, 160, 48)
local SHOP_COLOR = Color3.fromRGB(176, 92, 42)
local SIGN_COLOR = Color3.fromRGB(28, 26, 24)
local INK = Color3.fromRGB(236, 224, 196)
-- Greybox roles (m16): floor, wall, low cover (see over), tall cover.
local GREY_FLOOR = Color3.fromRGB(128, 128, 128)
local GREY_WALL = Color3.fromRGB(58, 64, 72)
local GREY_LOW = Color3.fromRGB(176, 104, 64)
local GREY_TALL = Color3.fromRGB(44, 44, 48)

-- The beacon model is authored with its origin on the base. Drop it onto
-- the pedestal top instead of the crystal anchor's center.
local BEACON_DROP = CFrame.new(0, -2.7, 0)

local function attachBeacon(anchor: BasePart): boolean
	local template = AssetModels.template("Beacon")
	if template == nil then
		return false
	end
	local visual = template:Clone()
	visual.Name = "MeshVisual"
	visual.Parent = anchor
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
	local delta = (anchor.CFrame * BEACON_DROP) * primary.CFrame:Inverse()
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = delta * descendant.CFrame
		end
	end
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = anchor
			weld.Part1 = descendant
			weld.Parent = descendant
		end
	end
	return true
end

local function anchoredPart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function MapBuilder.build(): MapHandles
	local previous = Workspace:FindFirstChild("Yard")
	if previous then
		previous:Destroy()
	end

	local yard = Instance.new("Folder")
	yard.Name = "Yard"
	yard.Parent = Workspace

	anchoredPart("Base", Vector3.new(96, 1, 96), CFrame.new(0, -0.5, 0), DIRT, Enum.Material.Asphalt, yard)

	-- Inner yard is 88 studs. Walls are 2 thick, so their centers sit at
	-- 45. North and south spans include the corners (92). The +Z wall
	-- leaves a 16-stud gap for two 8-stud gates.
	local wallHeight = 10
	local wallThick = 2
	local inner = 88
	local halfInner = inner / 2
	local wallCenter = halfInner + wallThick / 2
	local outerSpan = inner + wallThick * 2
	local gateWidth = 8
	local gap = gateWidth * 2
	local segment = (outerSpan - gap) / 2
	local segmentCenter = gap / 2 + segment / 2
	local wallY = wallHeight / 2

	anchoredPart(
		"WallSouth",
		Vector3.new(outerSpan, wallHeight, wallThick),
		CFrame.new(0, wallY, -wallCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)
	anchoredPart(
		"WallEast",
		Vector3.new(wallThick, wallHeight, outerSpan),
		CFrame.new(wallCenter, wallY, 0),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)
	-- The west wall has a 16-stud doorway (z -8 to 8) into the WestApron
	-- greybox (m16, ZoneLayout): spawn sees the beacon straight through it.
	local doorway = 16
	local westSegment = (outerSpan - doorway) / 2
	local westCenter = doorway / 2 + westSegment / 2
	anchoredPart(
		"WallWestSouth",
		Vector3.new(wallThick, wallHeight, westSegment),
		CFrame.new(-wallCenter, wallY, -westCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)
	anchoredPart(
		"WallWestNorth",
		Vector3.new(wallThick, wallHeight, westSegment),
		CFrame.new(-wallCenter, wallY, westCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)

	-- The greybox zones beyond the yard (m16): floors, walls and cover from
	-- ZoneLayout, in role colours, untextured on purpose.
	local greybox = Instance.new("Folder")
	greybox.Name = "Greybox"
	greybox.Parent = yard
	for _, box in ZoneLayout.floors do
		local center, size = ZoneLayout.partFor(box, 0)
		anchoredPart(box.name, size, CFrame.new(center), GREY_FLOOR, Enum.Material.SmoothPlastic, greybox)
	end
	for _, box in ZoneLayout.walls do
		local center, size = ZoneLayout.partFor(box, box.height)
		anchoredPart(box.name, size, CFrame.new(center), GREY_WALL, Enum.Material.SmoothPlastic, greybox)
	end
	for _, box in ZoneLayout.obstacles do
		local center, size = ZoneLayout.partFor(box, box.height)
		local tall = box.height > 4.5
		anchoredPart(
			box.name,
			size,
			CFrame.new(center),
			if tall then GREY_TALL else GREY_LOW,
			Enum.Material.SmoothPlastic,
			greybox
		)
	end
	anchoredPart(
		"WallNorthLeft",
		Vector3.new(segment, wallHeight, wallThick),
		CFrame.new(-segmentCenter, wallY, wallCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)
	anchoredPart(
		"WallNorthRight",
		Vector3.new(segment, wallHeight, wallThick),
		CFrame.new(segmentCenter, wallY, wallCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)

	local gateLeft = anchoredPart(
		"GateLeft",
		Vector3.new(gateWidth, wallHeight, wallThick),
		CFrame.new(-gateWidth / 2, wallY, wallCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)
	local gateRight = anchoredPart(
		"GateRight",
		Vector3.new(gateWidth, wallHeight, wallThick),
		CFrame.new(gateWidth / 2, wallY, wallCenter),
		STONE,
		Enum.Material.DiamondPlate,
		yard
	)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(6, 1, 6)
	-- From m16 players spawn in the WestApron, facing the beacon.
	spawn.Position = ZoneLayout.SPAWN
	spawn.Color = SPAWN_COLOR
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Parent = yard

	local beacon = Instance.new("Model")
	beacon.Name = "Beacon"
	-- Persistent: every client has the beacon from the start (m15).
	StreamingPlan.apply(beacon)
	beacon.Parent = yard

	local pedestal = anchoredPart(
		"Pedestal",
		Vector3.new(3, 6, 6),
		CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		BEACON_COLOR,
		Enum.Material.Neon,
		beacon
	)
	pedestal.Shape = Enum.PartType.Cylinder

	local beaconPrompt = Instance.new("ProximityPrompt")
	beaconPrompt.ActionText = "Start drill"
	beaconPrompt.ObjectText = "Beacon"
	beaconPrompt.HoldDuration = 0.4
	beaconPrompt.MaxActivationDistance = 12
	beaconPrompt.RequiresLineOfSight = false
	beaconPrompt.Parent = pedestal

	-- Two repair levers across the beacon ring, 40 studs apart: too far for
	-- one player to hold both. CoopService turns the prompts on (m16).
	local function lever(side: "Left" | "Right", x: number): ProximityPrompt
		local post = anchoredPart(
			"Lever" .. side,
			Vector3.new(0.8, 3, 0.8),
			CFrame.new(x, 1.5, 3),
			STONE,
			Enum.Material.DiamondPlate,
			beacon
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Pull"
		prompt.ObjectText = side .. " lever"
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 6
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = post
		return prompt
	end
	local leverPrompts = { left = lever("Left", -20), right = lever("Right", 20) }

	local crystalAnchor = anchoredPart(
		"CrystalAnchor",
		Vector3.new(2, 5, 2),
		CFrame.new(0, 6, 0),
		BEACON_COLOR,
		Enum.Material.Neon,
		beacon
	)
	crystalAnchor.Transparency = 1
	crystalAnchor.CanCollide = false
	crystalAnchor.CanTouch = false
	if not attachBeacon(crystalAnchor) then
		MeshForge.attach(crystalAnchor, "Crystal")
	end

	local padsFolder = Instance.new("Folder")
	padsFolder.Name = "CoinPads"
	padsFolder.Parent = yard

	local pads: { BasePart } = {}
	for index = 1, 6 do
		local angle = (index - 1) * (math.pi * 2 / 6)
		local pad = anchoredPart(
			"Pad" .. tostring(index),
			Vector3.new(4, 1, 4),
			CFrame.new(math.cos(angle) * 22, 0, math.sin(angle) * 22),
			PAD_COLOR,
			Enum.Material.Neon,
			padsFolder
		)
		pad:SetAttribute("PadIndex", index)
		CollectionService:AddTag(pad, "CoinPad")
		table.insert(pads, pad)
	end

	local shop = anchoredPart("Shop", Vector3.new(6, 6, 6), CFrame.new(28, 3, 28), SHOP_COLOR, Enum.Material.Neon, yard)
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.ActionText = "Open shop"
	shopPrompt.ObjectText = "Quartermaster"
	shopPrompt.Parent = shop

	local droneSpawn =
		anchoredPart("DroneSpawn", Vector3.new(2, 2, 2), CFrame.new(0, 4, 18), STONE, Enum.Material.SmoothPlastic, yard)
	droneSpawn.Transparency = 1
	droneSpawn.CanCollide = false
	droneSpawn.CanTouch = false
	droneSpawn.CanQuery = false

	-- Where the scrap crawler starts, in the south-west corner.
	local crawlerSpawn = anchoredPart(
		"CrawlerSpawn",
		Vector3.new(2, 2, 2),
		CFrame.new(-34, 2.5, -34),
		STONE,
		Enum.Material.SmoothPlastic,
		yard
	)
	crawlerSpawn.Transparency = 1
	crawlerSpawn.CanCollide = false
	crawlerSpawn.CanTouch = false
	crawlerSpawn.CanQuery = false

	-- Two stacks of scrap. They are solid, tall and in the crawler's way,
	-- which gives its pathfinding something to go around. The navigation
	-- mesh is built from whatever anchored geometry is in the yard.
	anchoredPart(
		"ScrapStack1",
		Vector3.new(12, 4, 2.5),
		CFrame.new(-6, 2, -8),
		Color3.fromRGB(120, 84, 60),
		Enum.Material.CorrodedMetal,
		yard
	)
	anchoredPart(
		"ScrapStack2",
		Vector3.new(2.5, 4, 12),
		CFrame.new(16, 2, -4),
		Color3.fromRGB(120, 84, 60),
		Enum.Material.CorrodedMetal,
		yard
	)

	local base = yard:FindFirstChild("Base")
	if base and base:IsA("BasePart") then
		WorldLook.apply(base, "asphalt")
	end
	for _, wallName in
		{ "WallSouth", "WallEast", "WallWest", "WallNorthLeft", "WallNorthRight", "GateLeft", "GateRight" }
	do
		local wall = yard:FindFirstChild(wallName)
		if wall and wall:IsA("BasePart") then
			WorldLook.apply(wall, "steel")
		end
	end
	WorldLook.apply(shop, "concrete")

	-- Floor plate inside the pad ring, clear of Pad1 at x=22 and the south pad.
	local walkway = anchoredPart(
		"Walkway",
		Vector3.new(20, 0.2, 8),
		CFrame.new(0, 0.12, 10),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.Metal,
		yard
	)
	WorldLook.apply(walkway, "plate")

	local function stationSign(name: string, position: Vector3, title: string, body: string)
		local board = anchoredPart(
			name,
			Vector3.new(8, 3.4, 0.35),
			CFrame.lookAt(position, Vector3.new(0, position.Y, 0)),
			SIGN_COLOR,
			Enum.Material.SmoothPlastic,
			yard
		)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Label"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 48
		gui.LightInfluence = 0
		gui.Brightness = 2
		gui.Parent = board

		local function fill(faceGui: SurfaceGui)
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 1)
			frame.BackgroundColor3 = Color3.fromRGB(28, 24, 18)
			frame.BorderSizePixel = 0
			frame.Parent = faceGui

			local heading = Instance.new("TextLabel")
			heading.BackgroundTransparency = 1
			heading.Position = UDim2.fromScale(0.06, 0.08)
			heading.Size = UDim2.fromScale(0.88, 0.38)
			heading.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
			heading.TextSize = 32
			heading.TextXAlignment = Enum.TextXAlignment.Left
			heading.TextColor3 = Color3.fromRGB(255, 210, 96)
			heading.Text = title
			heading.Parent = frame

			local detail = Instance.new("TextLabel")
			detail.BackgroundTransparency = 1
			detail.Position = UDim2.fromScale(0.06, 0.48)
			detail.Size = UDim2.fromScale(0.88, 0.42)
			detail.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
			detail.TextSize = 20
			detail.TextXAlignment = Enum.TextXAlignment.Left
			detail.TextYAlignment = Enum.TextYAlignment.Top
			detail.TextWrapped = true
			detail.TextColor3 = INK
			detail.Text = body
			detail.Parent = frame
		end

		fill(gui)
		local back = gui:Clone()
		back.Face = Enum.NormalId.Back
		back.Parent = board
		return board
	end

	local beaconSign = stationSign("BeaconSign", Vector3.new(0, 4.2, -8), "BEACON", "Hold E to start the drill")
	local shopSign = stationSign(
		"ShopSign",
		Vector3.new(22, 4.2, 22),
		"QUARTERMASTER",
		string.format("Speed %d   Shield %d   Pack %d", Config.SPEED_PRICE, Config.SHIELD_PRICE, Config.COIN_PACK_COINS)
	)
	local coinSign = stationSign(
		"CoinSign",
		Vector3.new(-16, 3.6, 16),
		"COIN PADS",
		string.format("Touch a pad. +%d coins", Config.COIN_VALUE)
	)
	local gateSign = stationSign("GateSign", Vector3.new(12, 6.2, 40), "YARD GATE", "Opens while the drill is active")

	local function glow(parent: BasePart, color: Color3, range: number, brightness: number, shadows: boolean)
		local light = Instance.new("PointLight")
		light.Name = "Glow"
		light.Color = color
		light.Brightness = brightness
		light.Range = range
		light.Shadows = shadows
		light.Parent = parent
	end

	local function motes(parent: BasePart, color: Color3, rate: number)
		local bits = Instance.new("ParticleEmitter")
		bits.Name = "Motes"
		bits.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		bits.Rate = rate
		bits.Lifetime = NumberRange.new(0.8, 1.4)
		bits.Speed = NumberRange.new(0.4, 1.2)
		bits.SpreadAngle = Vector2.new(20, 20)
		bits.LightEmission = 0.6
		bits.EmissionDirection = Enum.NormalId.Top
		bits.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		bits.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		bits.Color = ColorSequence.new(color)
		bits.Parent = parent
	end

	glow(pedestal, BEACON_COLOR, 24, 3, true)
	glow(shop, SHOP_COLOR, 20, 2.4, true)
	glow(beaconSign, Color3.fromRGB(255, 210, 120), 16, 2, false)
	glow(shopSign, Color3.fromRGB(255, 180, 90), 16, 2, false)
	glow(coinSign, PAD_COLOR, 14, 2, false)
	glow(gateSign, Color3.fromRGB(255, 210, 120), 16, 2, false)
	glow(gateLeft, Color3.fromRGB(255, 170, 80), 18, 1.8, false)
	glow(gateRight, Color3.fromRGB(255, 170, 80), 18, 1.8, false)
	motes(crystalAnchor, BEACON_COLOR, 10)
	for _, pad in pads do
		glow(pad, PAD_COLOR, 12, 2.2, false)
		motes(pad, PAD_COLOR, 4)
	end

	-- Hazard stripe in front of the gate, and a short pipe run on the west wall.
	anchoredPart(
		"Hazard",
		Vector3.new(16, 0.15, 1.2),
		CFrame.new(0, 0.2, 40),
		Color3.fromRGB(214, 160, 32),
		Enum.Material.Neon,
		yard
	)
	for index = 0, 3 do
		anchoredPart(
			"Bollard" .. tostring(index + 1),
			Vector3.new(0.7, 2.4, 0.7),
			CFrame.new(-40, 1.2, -12 + index * 8),
			Color3.fromRGB(176, 64, 36),
			Enum.Material.Metal,
			yard
		)
	end

	local handles: MapHandles = {
		yard = yard,
		pads = pads,
		beaconPrompt = beaconPrompt,
		leverPrompts = leverPrompts,
		shopPrompt = shopPrompt,
		gateLeft = gateLeft,
		gateRight = gateRight,
		droneSpawn = droneSpawn,
		crawlerSpawn = crawlerSpawn,
	}
	return handles
end

-- Builds the yard and keeps the handles, so the services that need a map
-- part ask for them through their deps (MapBuilder.handles) instead of
-- receiving them from the boot script.
function MapBuilder.start()
	built = MapBuilder.build()
end

-- The handles of the yard MapBuilder.start built.
function MapBuilder.handles(): MapHandles
	if built == nil then
		error("MapBuilder.handles was called before MapBuilder.start; add MapBuilder to deps", 2)
	end
	return built
end

return MapBuilder
