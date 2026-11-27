--!strict
-- A swing is a request, not a hit. The server checks that the wrench is
-- equipped, the origin is near the head, and the direction is nonzero.
-- Crawlers are tested with a ray of length WRENCH_RANGE that can only see
-- parts tagged Crawler. The client picks a direction; the server decides.
--
-- Lag compensation (m15). A drone is a table in DroneService, not a part,
-- so no ray can hit it. The client says which packet it was drawing (the
-- older packet's seq and the blend fraction); DroneService.sentTime turns
-- that into a server time and RewindBuffer.rewindTime clamps it to
-- MAX_REWIND. Each drone's history says where it was then, and a
-- swing-against-sphere test (radius 2) decides. Whichever target is closer
-- along the swing takes the hit.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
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
local Config = require(sharedFolder:WaitForChild("Config"))
local RewindBuffer = require(sharedFolder:WaitForChild("RewindBuffer"))
local AssetModels = require(childModule(sharedFolder, "AssetModels")) :: {
	template: (name: string) -> Model?,
}
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}
local DroneService = require(childModule(serverFolder, "DroneService")) :: {
	damageFromWrench: (amount: number, id: number?) -> boolean,
	histories: () -> { [number]: RewindBuffer.History },
	sentTime: (seq: unknown, alpha: unknown) -> number?,
	HIT_RADIUS: number,
}
local BadgeAwards = require(childModule(serverFolder, "BadgeAwards")) :: {
	award: (player: Player, key: "FIRST_DRILL" | "DRONE_DOWN") -> string,
}
local RemoteGuard = require(script.Parent.RemoteGuard)
local StrikeService = require(script.Parent.StrikeService)
local PlayerScopes = require(script.Parent.PlayerScopes)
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
CombatService.deps = {
	"BadgeAwards",
	"CrawlerService",
	"DroneService",
	"PlayerScopes",
	"RemoteGuard",
	"Remotes",
	"StrikeService",
}

local started = false
-- Up to m14 this table kept one entry per visitor forever. The PlayerAdded
-- handler in start now registers its cleanup in the player's scope.
local lastSwing: { [Player]: number } = {}
-- The wrench in StarterPack, built by init and handed out by start.
local wrench: Tool? = nil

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

-- init: builds the wrench into StarterPack. It does not yield, so the
-- wrench is there before the first character spawns.
local function createWrench()
	local existing = StarterPack:FindFirstChild("Wrench")
	if existing ~= nil and existing:IsA("Tool") then
		wrench = existing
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
	wrench = tool
end

-- Players who are already in the server when the wrench is made, and
-- players who respawn, get one copy if they have none.
local function give(player: Player)
	local tool = wrench
	local character = player.Character
	local backpack = player:FindFirstChild("Backpack")
	if tool == nil then
		return
	end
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

-- One cleanup per player, registered when they join: their swing entry
-- and the respawn connection go when the scope is cleaned.
local function onPlayerAdded(player: Player)
	local scope = PlayerScopes.For(player)
	scope:Add(function()
		lastSwing[player] = nil
	end)
	scope:Connect(player.CharacterAdded, function()
		task.defer(give, player)
	end)
	task.defer(give, player)
end

-- The drone a swing hits, judged where the player saw it: the id and how
-- far along the swing it was touched. seenSeq and alpha are what the client
-- claims it was drawing; anything unusable means now.
local function droneHit(origin: Vector3, direction: Vector3, seenSeq: unknown, alpha: unknown): (number?, number)
	local now = workspace:GetServerTimeNow()
	local at = RewindBuffer.rewindTime(now, DroneService.sentTime(seenSeq, alpha))
	local offset = direction.Unit * Config.WRENCH_RANGE
	local bestId: number? = nil
	local bestDistance = math.huge
	for id, history in DroneService.histories() do
		local position = RewindBuffer.at(history, at)
		if position ~= nil and RewindBuffer.rayHitsSphere(origin, offset, position, DroneService.HIT_RADIUS) then
			local distance = (position - origin).Magnitude
			if distance < bestDistance then
				bestId = id
				bestDistance = distance
			end
		end
	end
	return bestId, bestDistance
end

function CombatService.trySwing(
	player: Player,
	origin: unknown,
	direction: unknown,
	seenSeq: unknown?,
	alpha: unknown?
): string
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
		-- A swing from far away is a strike (m15); one alone does nothing.
		StrikeService.add(player, "swing_origin")
		return "rejected"
	end

	local now = workspace:GetServerTimeNow()
	local previousSwing = lastSwing[player]
	if previousSwing ~= nil and now - previousSwing < SWING_GAP then
		StrikeService.add(player, "swing_rate")
		return "rejected"
	end
	lastSwing[player] = now

	feedback(player, "swing", nil)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = CollectionService:GetTagged(CRAWLER_TAG)

	local result = workspace:Raycast(origin, direction.Unit * Config.WRENCH_RANGE, params)
	local tag = if result then targetTag(result.Instance) else nil
	local rayDistance = if result ~= nil and tag ~= nil then result.Distance else math.huge

	local droneId, droneDistance = droneHit(origin, direction, seenSeq, alpha)
	if droneId ~= nil and droneDistance < rayDistance then
		tag = DRONE_TAG
		rayDistance = droneDistance
	end
	if tag == nil then
		return "miss"
	end

	feedback(player, "hit", nil)
	if tag == CRAWLER_TAG then
		-- The crawler pays its own bounty, so there is no badge here.
		if result ~= nil then
			CrawlerService.damageFromWrench(player, result.Instance, Config.WRENCH_DAMAGE)
		end
		return "hit"
	end
	local destroyed = DroneService.damageFromWrench(Config.WRENCH_DAMAGE, droneId)
	if destroyed then
		-- The swing that finishes the drone earns DRONE_DOWN.
		BadgeAwards.award(player, "DRONE_DOWN")
	end
	return "hit"
end

function CombatService.init()
	createWrench()
end

function CombatService.start()
	if started then
		return
	end
	started = true

	-- RemoteGuard checks the rate and the two Vector3s first (m15).
	RemoteGuard.connect(
		"Swing",
		function(player: Player, origin: unknown, direction: unknown, seenSeq: unknown, alpha: unknown)
			-- Memory a swing allocates shows under CombatService in the
			-- Developer Console, not under the remote's default category.
			-- The event thread ends here, so an error cannot leak the label.
			debug.setmemorycategory("CombatService")
			CombatService.trySwing(player, origin, direction, seenSeq, alpha)
			debug.resetmemorycategory()
		end
	)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return CombatService
