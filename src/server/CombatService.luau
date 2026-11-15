--!strict
-- A swing is a request, not a hit. The server checks that the wrench is
-- equipped, the origin is near the head, and the direction is nonzero.
-- It then casts a ray of length WRENCH_RANGE that can only see parts tagged
-- Drone or Crawler. The client picks a direction; the raycast on the server
-- decides, and the tag says which service takes the damage.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local serverFolder = script.Parent
if serverFolder == nil then
	error("CombatService is not parented")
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
	WRENCH_DAMAGE: number,
	WRENCH_RANGE: number,
}
local AssetModels = require(childModule(sharedFolder, "AssetModels")) :: {
	template: (name: string) -> Model?,
}
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}
local DroneService = require(childModule(serverFolder, "DroneService")) :: {
	damageFromWrench: (amount: number) -> boolean,
}
local BadgeAwards = require(childModule(serverFolder, "BadgeAwards")) :: {
	award: (player: Player, key: "FIRST_DRILL" | "DRONE_DOWN") -> string,
}
local CrawlerService = require(childModule(serverFolder, "CrawlerService")) :: {
	damageFromWrench: (player: Player, hit: Instance, amount: number) -> boolean,
}

type FeedbackKind = Types.FeedbackKind

-- How far a client origin may sit from the head. Not a Config key.
local ORIGIN_MAX_STUDS = 8
local DRONE_TAG = "Drone"
local CRAWLER_TAG = "Crawler"
local SWING_GAP = 0.4

local CombatService = {}

local started = false
local lastSwing: { [Player]: number } = {}

local function feedback(player: Player, kind: FeedbackKind, text: string?)
	local event = Remotes.get("Feedback")
	if text == nil then
		event:FireClient(player, kind)
	else
		event:FireClient(player, kind, text)
	end
end

local function isFiniteVector(value: Vector3): boolean
	local magnitude = value.Magnitude
	return magnitude == magnitude and magnitude ~= math.huge
end

-- Which target tag this part, or the model it belongs to, carries.
local function targetTag(instance: Instance): string?
	local current: Instance? = instance
	while current do
		if CollectionService:HasTag(current, DRONE_TAG) then
			return DRONE_TAG
		end
		if CollectionService:HasTag(current, CRAWLER_TAG) then
			return CRAWLER_TAG
		end
		current = current.Parent
	end
	return nil
end

local function createWrench()
	if StarterPack:FindFirstChild("Wrench") then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = "Wrench"
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local template = AssetModels.template("Wrench")
	local uploaded = if template ~= nil then template:Clone() else nil
	local meshHandle = if uploaded ~= nil then uploaded:FindFirstChild("Handle", true) else nil
	if uploaded ~= nil and meshHandle ~= nil and meshHandle:IsA("BasePart") then
		meshHandle.CanCollide = false
		meshHandle.CanTouch = false
		meshHandle.CanQuery = false
		meshHandle.Massless = true
		meshHandle.Parent = tool
		uploaded:Destroy()
	else
		if uploaded ~= nil then
			uploaded:Destroy()
		end
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(1, 1, 3)
		handle.Color = Color3.fromRGB(192, 144, 64)
		handle.Material = Enum.Material.Metal
		handle.CanCollide = false
		handle.Massless = true
		handle.Parent = tool
	end

	tool.Parent = StarterPack

	local function give(player: Player)
		local character = player.Character
		local backpack = player:FindFirstChild("Backpack")
		if character and character:FindFirstChild("Wrench") then
			return
		end
		if backpack and backpack:FindFirstChild("Wrench") then
			return
		end
		if backpack then
			tool:Clone().Parent = backpack
		end
	end

	for _, player in game:GetService("Players"):GetPlayers() do
		give(player)
	end
	game:GetService("Players").PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(give, player)
		end)
		task.defer(give, player)
	end)
end

function CombatService.trySwing(player: Player, origin: unknown, direction: unknown): string
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return "rejected"
	end
	if not isFiniteVector(origin) or not isFiniteVector(direction) then
		return "rejected"
	end
	if direction.Magnitude < 1e-3 then
		return "rejected"
	end

	local character = player.Character
	if character == nil then
		return "rejected"
	end
	local tool = character:FindFirstChild("Wrench")
	if tool == nil or not tool:IsA("Tool") then
		return "rejected"
	end
	local head = character:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return "rejected"
	end
	if (origin - head.Position).Magnitude > ORIGIN_MAX_STUDS then
		return "rejected"
	end

	local now = workspace:GetServerTimeNow()
	local previousSwing = lastSwing[player]
	if previousSwing ~= nil and now - previousSwing < SWING_GAP then
		return "rejected"
	end
	lastSwing[player] = now

	feedback(player, "swing", nil)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local targets = CollectionService:GetTagged(DRONE_TAG)
	for _, crawler in CollectionService:GetTagged(CRAWLER_TAG) do
		table.insert(targets, crawler)
	end
	params.FilterDescendantsInstances = targets

	local result = workspace:Raycast(origin, direction.Unit * Config.WRENCH_RANGE, params)
	local tag = if result then targetTag(result.Instance) else nil
	if result == nil or tag == nil then
		return "miss"
	end

	feedback(player, "hit", nil)
	if tag == CRAWLER_TAG then
		-- The crawler pays its own bounty, so there is no badge here.
		CrawlerService.damageFromWrench(player, result.Instance, Config.WRENCH_DAMAGE)
		return "hit"
	end
	local destroyed = DroneService.damageFromWrench(Config.WRENCH_DAMAGE)
	if destroyed then
		-- The swing that finishes the drone earns DRONE_DOWN.
		BadgeAwards.award(player, "DRONE_DOWN")
	end
	return "hit"
end

function CombatService.start()
	if started then
		return
	end
	started = true

	createWrench()
	Remotes.get("Swing").OnServerEvent:Connect(function(player: Player, origin: unknown, direction: unknown)
		CombatService.trySwing(player, origin, direction)
	end)
end

return CombatService
