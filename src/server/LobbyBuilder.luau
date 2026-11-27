--!strict

-- The lobby is built in code, like the yard, so the same place file works
-- for both places and Play needs no hand-made map. It is small on
-- purpose: a floor, a spawn, a pad with a prompt that joins the queue, and
-- a board that shows the best matches. QueueService reads the prompt,
-- LeaderboardService writes the board.

local Workspace = game:GetService("Workspace")

local WorldLook = require(script.Parent.WorldLook)

export type LobbyHandles = {
	folder: Folder,
	spawn: SpawnLocation,
	queuePrompt: ProximityPrompt,
	board: TextLabel,
}

local FLOOR_COLOR = Color3.fromRGB(58, 56, 62)
local PAD_COLOR = Color3.fromRGB(255, 190, 70)
local BOARD_COLOR = Color3.fromRGB(28, 24, 18)
local INK = Color3.fromRGB(245, 247, 250)

local LobbyBuilder = {}
LobbyBuilder.deps = { "WorldLook" }

local built: LobbyHandles? = nil

local function anchored(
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

function LobbyBuilder.build(): LobbyHandles
	local previous = Workspace:FindFirstChild("Lobby")
	if previous then
		previous:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	folder.Parent = Workspace

	local floor =
		anchored("Floor", Vector3.new(100, 1, 100), CFrame.new(0, -0.5, 0), FLOOR_COLOR, Enum.Material.Concrete, folder)
	WorldLook.apply(floor, "concrete")

	-- Players arrive here. The pad is on the way to the board.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(0, 0.5, 30)
	spawn.Color = Color3.fromRGB(90, 88, 96)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Transparency = 0.5
	spawn.Parent = folder

	local pad =
		anchored("QueuePad", Vector3.new(10, 1, 10), CFrame.new(0, 0.5, 4), PAD_COLOR, Enum.Material.Neon, folder)
	local light = Instance.new("PointLight")
	light.Color = PAD_COLOR
	light.Range = 18
	light.Brightness = 2
	light.Parent = pad

	local queuePrompt = Instance.new("ProximityPrompt")
	queuePrompt.ActionText = "Join the next drill"
	queuePrompt.ObjectText = "Match queue"
	queuePrompt.HoldDuration = 0.3
	queuePrompt.MaxActivationDistance = 12
	queuePrompt.Parent = pad

	local boardPart = anchored(
		"Board",
		Vector3.new(24, 14, 1),
		CFrame.lookAt(Vector3.new(0, 8, -40), Vector3.new(0, 8, 30)),
		BOARD_COLOR,
		Enum.Material.SmoothPlastic,
		folder
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = boardPart

	local heading = Instance.new("TextLabel")
	heading.Name = "Heading"
	heading.BackgroundTransparency = 1
	heading.Position = UDim2.fromScale(0.05, 0.04)
	heading.Size = UDim2.fromScale(0.9, 0.14)
	heading.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	heading.TextScaled = true
	heading.TextColor3 = PAD_COLOR
	heading.Text = "BEST DRILLS"
	heading.Parent = gui

	local board = Instance.new("TextLabel")
	board.Name = "Scores"
	board.BackgroundTransparency = 1
	board.Position = UDim2.fromScale(0.08, 0.2)
	board.Size = UDim2.fromScale(0.84, 0.76)
	board.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	board.TextSize = 36
	board.TextColor3 = INK
	board.TextXAlignment = Enum.TextXAlignment.Left
	board.TextYAlignment = Enum.TextYAlignment.Top
	board.Text = "Loading..."
	board.Parent = gui

	local handles: LobbyHandles = {
		folder = folder,
		spawn = spawn,
		queuePrompt = queuePrompt,
		board = board,
	}
	return handles
end

-- Builds the lobby and keeps the handles for QueueService and
-- LeaderboardService, which ask for them through their deps.
function LobbyBuilder.start()
	built = LobbyBuilder.build()
end

-- The handles of the lobby LobbyBuilder.start built.
function LobbyBuilder.handles(): LobbyHandles
	if built == nil then
		error("LobbyBuilder.handles was called before LobbyBuilder.start; add LobbyBuilder to deps", 2)
	end
	return built
end

return LobbyBuilder
