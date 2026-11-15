--!strict
-- Server authority: the drone is an anchored part the server moves on
-- Heartbeat. Clients do not submit a position. Stun, health, shield charges,
-- and touch damage are server state. A wrench can only hurt the drone
-- through damageFromWrench after CombatService has accepted the swing.
-- The rotors are Motor6D joints on the server and spin on each client
-- (RotorClient), because spinning is a look, not a game rule.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local serverFolder = script.Parent
if serverFolder == nil then
	error("DroneService is not parented")
end

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")

local function childModule(parent: Instance, name: string): ModuleScript
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " must be a ModuleScript")
	end
	return child
end

local Types = require(sharedFolder:WaitForChild("Types"))
local Config = require(childModule(sharedFolder, "Config")) :: {
	DRONE_SPEED: number,
	DRONE_DAMAGE: number,
	DRONE_HIT_COOLDOWN: number,
	DRONE_MAX_HEALTH: number,
	STUN_SECONDS: number,
}
local AssetModels = require(childModule(sharedFolder, "AssetModels")) :: {
	template: (name: string) -> Model?,
}
local MeshForge = require(childModule(sharedFolder, "MeshForge")) :: {
	attach: (parent: BasePart, meshName: "Coin" | "Crystal" | "Drone") -> Instance,
}
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}

type FeedbackKind = Types.FeedbackKind

type Drone = {
	model: Model,
	root: BasePart,
	colors: { [BasePart]: Color3 },
	hits: { [Player]: number },
	highlight: Highlight,
	healthBar: Frame,
}

-- Contract distances that are not keys in Shared.Config.
local HOVER_Y = 4
local STOP_DISTANCE = 3
local RESPAWN_SECONDS = 3
local DRONE_TAG = "Drone"
local BASE_COLOR = Color3.fromRGB(64, 92, 84)
local STUN_COLOR = Color3.new(1, 1, 1)

local DroneService = {}

local started = false
local active = false
local current: Drone? = nil
local respawnGeneration = 0
local spawnPivot = CFrame.new(0, HOVER_Y, 18)
local container: Instance = workspace

local function feedback(player: Player, kind: FeedbackKind, text: string?)
	local event = Remotes.get("Feedback")
	if text == nil then
		event:FireClient(player, kind)
	else
		event:FireClient(player, kind, text)
	end
end

local function feedbackAll(kind: FeedbackKind, text: string?)
	local event = Remotes.get("Feedback")
	if text == nil then
		event:FireAllClients(kind)
	else
		event:FireAllClients(kind, text)
	end
end

local function shieldCharges(player: Player): number
	local charges = player:GetAttribute("ShieldCharges")
	if typeof(charges) == "number" then
		return charges
	end
	return 0
end

local function readHealth(root: BasePart): number
	local health = root:GetAttribute("Health")
	if typeof(health) == "number" then
		return health
	end
	return 0
end

local function isStunned(root: BasePart): boolean
	local untilTime = root:GetAttribute("StunnedUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

local function nearestLivingRoot(fromPosition: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local rootPart = character:FindFirstChild("HumanoidRootPart")
			if humanoid and humanoid.Health > 0 and rootPart and rootPart:IsA("BasePart") then
				local distance = (rootPart.Position - fromPosition).Magnitude
				if distance < bestDistance then
					bestDistance = distance
					best = rootPart
				end
			end
		end
	end
	return best
end

local function applyTouch(drone: Drone, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	if player == nil then
		return
	end

	local now = workspace:GetServerTimeNow()
	local readyAt = drone.hits[player]
	if readyAt ~= nil and now < readyAt then
		return
	end
	drone.hits[player] = now + Config.DRONE_HIT_COOLDOWN

	if shieldCharges(player) > 0 then
		player:SetAttribute("ShieldCharges", 0)
		feedback(player, "toast", "Shield broke")
		return
	end

	humanoid:TakeDamage(Config.DRONE_DAMAGE)
	feedback(player, "hurt", nil)
end

-- Anchored parts moved with PivotTo do not fire Touched. The server
-- measures distance instead, which is also harder for a client to fake.
local TOUCH_RADIUS = 3.4

local function touchNearby(drone: Drone)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if character and rootPart and rootPart:IsA("BasePart") then
			local offset = rootPart.Position - drone.root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= TOUCH_RADIUS and math.abs(offset.Y) < 6 then
				applyTouch(drone, character)
			end
		end
	end
end

local function clearDrone()
	local drone = current
	current = nil
	if drone then
		drone.model:Destroy()
	end
end

local function collectColors(model: Model): { [BasePart]: Color3 }
	local colors: { [BasePart]: Color3 } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			colors[descendant] = descendant.Color
		end
	end
	return colors
end

local function paint(drone: Drone, stunned: boolean)
	for part, color in drone.colors do
		if part.Parent then
			local nextColor = if stunned then STUN_COLOR else color
			if part.Color ~= nextColor then
				part.Color = nextColor
			end
		end
	end
	if drone.highlight.Parent then
		drone.highlight.Enabled = stunned
	end
	local health = readHealth(drone.root)
	local ratio = math.clamp(health / Config.DRONE_MAX_HEALTH, 0, 1)
	drone.healthBar.Size = UDim2.fromScale(ratio, 1)
end

local function stun(drone: Drone)
	drone.root:SetAttribute("StunnedUntil", workspace:GetServerTimeNow() + Config.STUN_SECONDS)
	paint(drone, true)
end

local function attachUploaded(parent: BasePart, assetName: string): boolean
	local template = AssetModels.template(assetName)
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

local function spawnDrone()
	local generation = respawnGeneration
	clearDrone()

	local model = Instance.new("Model")
	model.Name = "Drone"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(3, 1.5, 3)
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = true
	root.CanQuery = true
	root.Color = BASE_COLOR
	root.Material = Enum.Material.SmoothPlastic
	root:SetAttribute("Health", Config.DRONE_MAX_HEALTH)
	root:SetAttribute("StunnedUntil", 0)
	CollectionService:AddTag(root, DRONE_TAG)
	root.Parent = model
	model.PrimaryPart = root
	model:PivotTo(spawnPivot)

	if attachUploaded(root, "Drone") then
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
	if generation ~= respawnGeneration or not active then
		model:Destroy()
		return
	end

	local drone: Drone = {
		model = model,
		root = root,
		colors = collectColors(model),
		hits = {},
		highlight = highlight,
		healthBar = healthBar,
	}
	current = drone
	model.Parent = container
end

local function destroyAndMaybeRespawn()
	feedbackAll("hit", nil)
	clearDrone()
	local generation = respawnGeneration
	task.delay(RESPAWN_SECONDS, function()
		if generation ~= respawnGeneration or not active then
			return
		end
		spawnDrone()
	end)
end

-- Returns true when this hit destroyed the drone.
local function applyDamage(amount: number): boolean
	local drone = current
	if drone == nil or drone.model.Parent == nil then
		return false
	end

	stun(drone)
	local health = readHealth(drone.root) - amount
	drone.root:SetAttribute("Health", health)
	if health <= 0 then
		destroyAndMaybeRespawn()
		return true
	end
	return false
end

function DroneService.damageFromWrench(amount: number): boolean
	return applyDamage(amount)
end

function DroneService.damage(amount: number): boolean
	return applyDamage(amount)
end

local function moveDrone(drone: Drone, dt: number)
	local root = drone.root
	local pos = Vector3.new(root.Position.X, HOVER_Y, root.Position.Z)
	local rotation = root.CFrame.Rotation
	local target = nearestLivingRoot(root.Position)
	if target then
		local flat = Vector3.new(target.Position.X - pos.X, 0, target.Position.Z - pos.Z)
		local distance = flat.Magnitude
		if distance > STOP_DISTANCE then
			local travel = math.min(Config.DRONE_SPEED * dt, distance - STOP_DISTANCE)
			local direction = flat.Unit
			pos += direction * travel
			rotation = CFrame.lookAt(Vector3.zero, direction).Rotation
		end
	end
	drone.model:PivotTo(CFrame.new(pos) * rotation)
end

local function stepDrone(dt: number)
	local drone = current
	if not active or drone == nil or drone.model.Parent == nil then
		return
	end

	local stunned = isStunned(drone.root)
	paint(drone, stunned)
	if not stunned then
		moveDrone(drone, dt)
	end
	touchNearby(drone)
end

function DroneService.start(spawnPart: BasePart): { setActive: (boolean) -> () }
	if not started then
		started = true
		spawnPivot = CFrame.new(spawnPart.Position.X, HOVER_Y, spawnPart.Position.Z)
		-- Look the model up once at boot, so a missing drone mesh warns
		-- before the first round instead of in the middle of one.
		AssetModels.template("Drone")
		container = if spawnPart.Parent ~= nil then spawnPart.Parent else workspace

		Players.PlayerRemoving:Connect(function(player: Player)
			local drone = current
			if drone then
				drone.hits[player] = nil
			end
		end)

		RunService.Heartbeat:Connect(function(dt: number)
			stepDrone(dt)
		end)
	end

	local function setActive(on: boolean)
		if on then
			if active then
				return
			end
			active = true
			spawnDrone()
			return
		end
		active = false
		respawnGeneration += 1
		clearDrone()
	end

	return {
		setActive = setActive,
	}
end

return DroneService
