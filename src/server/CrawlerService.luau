--!strict

-- The scrap crawler is a ground NPC. It is a Humanoid on a single body
-- part, so the engine does the walking: Humanoid:MoveTo sends it to a
-- point, and PathfindingService says which points get it around the
-- scrap stacks. CrawlerBrain makes the decisions (see its header); this
-- module is the muscle. One scheduler runs ten times a second for all the
-- crawlers, and each crawler takes one step:
--
--   look  the nearest living target (the test target, or what the
--         SenseWorker Actors found on the last tick)
--   think CrawlerBrain.nextState, and enter the new state if it changed
--   act   Chase follows a computed path, Attack bites, Stunned waits
--
-- Looking is the part that only reads, so it runs in parallel. The
-- scheduler snapshots the players (and, during a load test, the LoadBot
-- models) as plain tables, splits the crawlers into batches with
-- FrameBudget.splitBatches and sends one batch to each of 8 Actors. Each
-- Actor runs SenseWorker, which writes the nearest target's id into the
-- `targets` SharedTable. The scheduler reads it on the next tick, so a
-- crawler acts on what it sensed 0.1 s ago. Pathfinding, MoveTo and
-- attributes change the world, so they stay on the main thread. A crawler
-- with no result yet (the Actors have not started, or it is new) is
-- sensed serially with the same FrameBudget.sense.
--
-- A path is recomputed only when CrawlerBrain.shouldRepath says so: the
-- target moved, Path.Blocked fired ahead of us, or the crawler has not
-- moved for CRAWLER_STUCK_SECONDS. The server owns the crawler's physics
-- (SetNetworkOwner(nil)), so no player's client can steer it. Like the
-- drone, it hurts by a server distance check, and only the wrench can
-- hurt it (CombatService raycasts parts tagged Crawler).

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(script.Parent.Remotes)
local WaveCurve = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WaveCurve"))
local StreamingPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StreamingPlan"))
local FrameBudget = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameBudget"))
local CrawlerBrain = require(script.Parent.CrawlerBrain)
local DataService = require(script.Parent.DataService)
local Analytics = require(script.Parent.Analytics)
local GameEvents = require(script.Parent.GameEvents)

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	CRAWLER_SPEED: number,
	CRAWLER_DAMAGE: number,
	CRAWLER_MAX_HEALTH: number,
	CRAWLER_HIT_COOLDOWN: number,
	CRAWLER_STUN_SECONDS: number,
	CRAWLER_RESPAWN_SECONDS: number,
	CRAWLER_BOUNTY: number,
	CRAWLER_ATTACK_RANGE: number,
	CRAWLER_RETRY_SECONDS: number,
	CRAWLER_REACH: number,
	CRAWLER_STUCK_SECONDS: number,
	CRAWLER_TICK_SECONDS: number,
}

type Crawler = {
	id: number,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	path: Path,
	state: CrawlerBrain.State,
	waypoints: { PathWaypoint },
	nextIndex: number,
	lastPathAt: number,
	lastTargetPos: Vector3?,
	pathFailed: boolean,
	retryAt: number,
	blockedAhead: boolean,
	progressPos: Vector3,
	progressAt: number,
	hits: { [Player]: number },
	baseColor: Color3,
	alive: boolean,
	-- True while this crawler's step is running (computePath yields), so
	-- the scheduler does not start a second step on top of it.
	busy: boolean,
}

-- One sensed entity this tick: a player's character or a LoadBot.
type Entity = { position: Vector3, alive: boolean }

local CRAWLER_TAG = "Crawler"
local LOAD_BOT_TAG = "LoadBot"
local SENSE_ACTORS = 8
local BODY_COLOR = Color3.fromRGB(150, 84, 48)
local STUN_COLOR = Color3.new(1, 1, 1)
-- The root part stands this far above the floor on a Humanoid with no legs.
local HIP_HEIGHT = 0.5
local ROOT_SIZE = Vector3.new(3, 2, 3)

local CrawlerService = {}
CrawlerService.deps = { "Analytics", "DataService", "MapBuilder", "Remotes" }

local started = false
local active = false
local generation = 0
local spawnPosition = Vector3.new(-34, 2.5, -34)
local container: Instance = workspace
local crawlers: { [Model]: Crawler } = {}
local wantCount = 1
local nextCrawlerId = 0
local sinceTick = 0
-- Sensing: the Actors that run SenseWorker, the SharedTable they write
-- (crawler id to the target's id, 0 for nobody), and an id for every
-- player or bot ever sensed (a weak table, so a left player is dropped).
local senseActors: { Actor } = {}
local targets = SharedTable.new()
-- Ids of crawlers removed recently, cleared from targets again on the next
-- ticks in case a batch already in flight wrote them back.
local removedIds: { { id: number, ticks: number } } = {}
local entityIds: { [Instance]: number } = {}
setmetatable(entityIds, { __mode = "k" })
local nextEntityId = 0
-- Test only: told how many milliseconds each scheduler tick took.
local probe: ((ms: number) -> ())? = nil

local function feedback(player: Player, kind: string, text: string?)
	local event = Remotes.get("Feedback")
	if text == nil then
		event:FireClient(player, kind)
	else
		event:FireClient(player, kind, text)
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

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function entityId(instance: Instance): number
	local id = entityIds[instance]
	if id == nil then
		nextEntityId += 1
		id = nextEntityId
		entityIds[instance] = id
	end
	return id
end

local function characterEntity(character: Model?): Entity?
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and rootPart and rootPart:IsA("BasePart") then
		return { position = rootPart.Position, alive = humanoid.Health > 0 }
	end
	return nil
end

-- Everything a crawler may chase this tick, as plain data: the entity by
-- id, and the list the Actors read. Living players always count. LoadBot
-- models count only while the LoadTest workspace attribute is true; the
-- game never sets it, LoadHarness does.
local function snapshotTargets(): ({ [number]: Entity }, { FrameBudget.Player })
	local byId: { [number]: Entity } = {}
	local list: { FrameBudget.Player } = {}
	local function add(key: Instance, character: Model?)
		local entity = characterEntity(character)
		if entity ~= nil and entity.alive then
			local id = entityId(key)
			byId[id] = entity
			table.insert(list, { id = id, position = entity.position, alive = true })
		end
	end
	for _, player in Players:GetPlayers() do
		add(player, player.Character)
	end
	if workspace:GetAttribute("LoadTest") == true then
		for _, bot in CollectionService:GetTagged(LOAD_BOT_TAG) do
			if bot:IsA("Model") then
				add(bot, bot)
			end
		end
	end
	return byId, list
end

-- The thing to chase and how far away it is. A test can pin a target by
-- setting the TestTarget Vector3 attribute on the crawler's root; the
-- game never sets it. Otherwise it is the nearest living target the
-- Actors found on the last tick, looked up in this tick's snapshot.
local function findTarget(
	crawler: Crawler,
	byId: { [number]: Entity },
	list: { FrameBudget.Player }
): (Vector3?, number?)
	local root = crawler.root
	local pinned = root:GetAttribute("TestTarget")
	if typeof(pinned) == "Vector3" then
		return pinned, flatDistance(pinned, root.Position)
	end
	local sensed = targets[crawler.id]
	if typeof(sensed) ~= "number" then
		-- No result yet: sense this one crawler here.
		sensed = FrameBudget.sense(root.Position, list) or 0
	end
	local entity = if sensed ~= 0 then byId[sensed :: number] else nil
	if entity == nil then
		return nil, nil
	end
	return entity.position, flatDistance(entity.position, root.Position)
end

local function buildModel(position: Vector3): (Model, BasePart, Humanoid)
	local model = Instance.new("Model")
	model.Name = "Crawler"
	-- Atomic: a client gets the whole crawler or none of it (m15).
	StreamingPlan.apply(model)

	-- The HumanoidRootPart is the body. A Humanoid needs one, and the
	-- wrench's raycast then hits it (and its children) directly.
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = ROOT_SIZE
	root.Color = BODY_COLOR
	root.Material = Enum.Material.Metal
	root.CFrame = CFrame.new(position)
	root.CanQuery = true
	root.Parent = model
	model.PrimaryPart = root

	local eye = Instance.new("Part")
	eye.Name = "Eye"
	eye.Size = Vector3.new(1.6, 0.5, 0.3)
	eye.Color = Color3.fromRGB(255, 70, 55)
	eye.Material = Enum.Material.Neon
	eye.CanCollide = false
	eye.CanTouch = false
	eye.CanQuery = false
	eye.Massless = true
	eye.CFrame = root.CFrame * CFrame.new(0, 0.3, -1.55)
	eye.Parent = root
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = eye
	weld.Parent = eye

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.HipHeight = HIP_HEIGHT
	humanoid.WalkSpeed = Config.CRAWLER_SPEED
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	root:SetAttribute("Health", Config.CRAWLER_MAX_HEALTH)
	root:SetAttribute("StunnedUntil", 0)
	root:SetAttribute("State", "Idle")
	CollectionService:AddTag(root, CRAWLER_TAG)
	return model, root, humanoid
end

local function paint(crawler: Crawler)
	crawler.root.Color = if crawler.state == "Stunned" then STUN_COLOR else crawler.baseColor
end

local function stop(crawler: Crawler)
	-- MoveTo to where we stand cancels the walk in progress.
	crawler.humanoid:MoveTo(crawler.root.Position)
end

local function enter(crawler: Crawler, state: CrawlerBrain.State)
	crawler.state = state
	crawler.root:SetAttribute("State", state)
	if state == "Chase" then
		-- Forget the old path, so the first Chase tick computes a fresh one.
		crawler.waypoints = {}
		crawler.nextIndex = 1
		crawler.lastPathAt = -math.huge
		crawler.lastTargetPos = nil
		crawler.blockedAhead = false
		crawler.progressPos = crawler.root.Position
		crawler.progressAt = os.clock()
	else
		stop(crawler)
	end
	paint(crawler)
end

local function computePath(crawler: Crawler, target: Vector3, now: number)
	crawler.lastPathAt = now
	crawler.lastTargetPos = target
	crawler.blockedAhead = false
	-- ComputeAsync yields, so the crawler may be gone when it returns.
	local ok = pcall(function()
		crawler.path:ComputeAsync(crawler.root.Position, target)
	end)
	if not crawler.alive then
		return
	end
	if not ok or crawler.path.Status ~= Enum.PathStatus.Success then
		-- Give up for a moment. The brain turns this into Idle, and the
		-- loop clears the flag once CRAWLER_RETRY_SECONDS have passed.
		crawler.pathFailed = true
		crawler.retryAt = now + Config.CRAWLER_RETRY_SECONDS
		crawler.waypoints = {}
		return
	end
	crawler.waypoints = crawler.path:GetWaypoints()
	-- Waypoint 1 is where the crawler already stands.
	crawler.nextIndex = 2
end

local function follow(crawler: Crawler, target: Vector3)
	local root = crawler.root
	local waypoint: PathWaypoint? = crawler.waypoints[crawler.nextIndex]
	if waypoint ~= nil and flatDistance(waypoint.Position, root.Position) < Config.CRAWLER_REACH then
		crawler.nextIndex += 1
		waypoint = crawler.waypoints[crawler.nextIndex]
	end
	if waypoint == nil then
		-- The path is used up, and the target has not moved far enough
		-- to be worth a new one. Close the last few studs directly.
		crawler.humanoid:MoveTo(target)
		return
	end
	if waypoint.Action == Enum.PathWaypointAction.Jump then
		crawler.humanoid.Jump = true
	end
	crawler.humanoid:MoveTo(waypoint.Position)
end

local function chase(crawler: Crawler, target: Vector3, now: number)
	-- Not moving for a while means something the mesh did not show is in
	-- the way. Treat it like a block and ask for a new path.
	if (crawler.root.Position - crawler.progressPos).Magnitude > 1 then
		crawler.progressPos = crawler.root.Position
		crawler.progressAt = now
	elseif now - crawler.progressAt > Config.CRAWLER_STUCK_SECONDS then
		crawler.blockedAhead = true
		crawler.progressAt = now
	end

	local lastTarget = crawler.lastTargetPos
	local moved = if lastTarget then (target - lastTarget).Magnitude else math.huge
	if CrawlerBrain.shouldRepath(now, crawler.lastPathAt, moved, crawler.blockedAhead) then
		computePath(crawler, target, now)
		if not crawler.alive or crawler.pathFailed then
			return
		end
	end
	follow(crawler, target)
end

local function bite(crawler: Crawler, player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	local readyAt = crawler.hits[player]
	if readyAt ~= nil and now < readyAt then
		return
	end
	crawler.hits[player] = now + Config.CRAWLER_HIT_COOLDOWN
	if shieldCharges(player) > 0 then
		player:SetAttribute("ShieldCharges", 0)
		feedback(player, "toast", "Shield broke")
		return
	end
	humanoid:TakeDamage(Config.CRAWLER_DAMAGE)
	feedback(player, "hurt", nil)
end

local function attack(crawler: Crawler)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if character and rootPart and rootPart:IsA("BasePart") then
			local offset = rootPart.Position - crawler.root.Position
			if
				Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.CRAWLER_ATTACK_RANGE
				and math.abs(offset.Y) < 6
			then
				bite(crawler, player, character)
			end
		end
	end
end

local function tick(crawler: Crawler, byId: { [number]: Entity }, list: { FrameBudget.Player })
	local now = os.clock()
	if crawler.pathFailed and now >= crawler.retryAt then
		crawler.pathFailed = false
	end
	local target, distance = findTarget(crawler, byId, list)
	local nextState: CrawlerBrain.State = CrawlerBrain.nextState(crawler.state, {
		stunned = isStunned(crawler.root),
		targetDistance = distance,
		pathFailed = crawler.pathFailed,
	})
	if nextState ~= crawler.state then
		enter(crawler, nextState)
	end
	if crawler.state == "Chase" and target ~= nil then
		chase(crawler, target, now)
	elseif crawler.state == "Attack" then
		attack(crawler)
	end
end

local function remove(crawler: Crawler)
	crawler.alive = false
	crawlers[crawler.model] = nil
	targets[crawler.id] = nil
	-- A batch already sent may write this id back; clear it again later.
	table.insert(removedIds, { id = crawler.id, ticks = 2 })
	crawler.path:Destroy()
	crawler.model:Destroy()
end

local function spawnCrawler(position: Vector3): Crawler
	local model, root, humanoid = buildModel(position)
	local path = PathfindingService:CreatePath(CrawlerBrain.agentParams())
	nextCrawlerId += 1
	local crawler: Crawler = {
		id = nextCrawlerId,
		model = model,
		root = root,
		humanoid = humanoid,
		path = path,
		state = "Idle",
		waypoints = {},
		nextIndex = 1,
		lastPathAt = -math.huge,
		lastTargetPos = nil,
		pathFailed = false,
		retryAt = 0,
		blockedAhead = false,
		progressPos = root.Position,
		progressAt = os.clock(),
		hits = {},
		baseColor = BODY_COLOR,
		alive = true,
		busy = false,
	}
	crawlers[model] = crawler

	path.Blocked:Connect(function(blockedIndex: number)
		-- A block behind us does not matter. Ahead of us, it does.
		if blockedIndex >= crawler.nextIndex then
			crawler.blockedAhead = true
		end
	end)

	model.Parent = container
	-- The server simulates this body. Without this, the engine hands a
	-- nearby player's client the physics, and that client could move it.
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	return crawler
end

-- Sends the crawlers that need sensing to the Actors, one batch each.
-- Only the Actors that have bound "Sense" (they set Ready) get one.
local function dispatchSensing(list: { FrameBudget.Player })
	local ready: { Actor } = {}
	for _, actor in senseActors do
		if actor:GetAttribute("Ready") == true then
			table.insert(ready, actor)
		end
	end
	if #ready == 0 then
		return
	end
	local sensing: { FrameBudget.Crawler } = {}
	for _, crawler in crawlers do
		if typeof(crawler.root:GetAttribute("TestTarget")) ~= "Vector3" then
			table.insert(sensing, { id = crawler.id, position = crawler.root.Position })
		end
	end
	for index, range in FrameBudget.splitBatches(#sensing, #ready) do
		ready[index]:SendMessage("Sense", table.move(sensing, range[1], range[2], 1, {}), list, targets)
	end
end

-- The one scheduler: ten times a second, step every crawler and send the
-- next sensing to the Actors. A step that yields (a path being computed)
-- keeps its crawler busy, and the scheduler skips it until it is done.
local function schedule()
	for index = #removedIds, 1, -1 do
		local entry = removedIds[index]
		targets[entry.id] = nil
		entry.ticks -= 1
		if entry.ticks <= 0 then
			table.remove(removedIds, index)
		end
	end
	debug.profilebegin("CrawlerService")
	local began = os.clock()
	local byId, list = snapshotTargets()
	for _, crawler in table.clone(crawlers) do
		if crawler.model.Parent == nil then
			remove(crawler)
		elseif not crawler.busy then
			crawler.busy = true
			task.spawn(function()
				tick(crawler, byId, list)
				crawler.busy = false
			end)
		end
	end
	dispatchSensing(list)
	if probe ~= nil then
		probe((os.clock() - began) * 1000)
	end
	debug.profileend()
end

local function crawlerFor(instance: Instance): Crawler?
	local model = instance:FindFirstAncestorOfClass("Model")
	if model == nil then
		return nil
	end
	return crawlers[model]
end

local function scheduleRespawn()
	local thisGeneration = generation
	task.delay(Config.CRAWLER_RESPAWN_SECONDS, function()
		if thisGeneration ~= generation or not active then
			return
		end
		spawnCrawler(spawnPosition)
	end)
end

-- Returns true when this hit destroyed the crawler. The player earns the
-- bounty for the kill.
function CrawlerService.damageFromWrench(player: Player, hit: Instance, amount: number): boolean
	local crawler = crawlerFor(hit)
	if crawler == nil or not crawler.alive then
		return false
	end
	local health = readHealth(crawler.root) - amount
	crawler.root:SetAttribute("Health", health)
	crawler.root:SetAttribute("StunnedUntil", workspace:GetServerTimeNow() + Config.CRAWLER_STUN_SECONDS)
	if health > 0 then
		return false
	end
	remove(crawler)
	GameEvents.fire(player, "crawler_down")
	local balance = DataService.addCoins(player, Config.CRAWLER_BOUNTY)
	Analytics.coinSource(
		player,
		Config.CRAWLER_BOUNTY,
		balance,
		Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
		"CrawlerBounty"
	)
	feedback(player, "toast", string.format("+%d crawler bounty", Config.CRAWLER_BOUNTY))
	if active then
		scheduleRespawn()
	end
	return true
end

-- Test only: a crawler that chases a fixed point instead of a player, and
-- exists whether or not a round is running. The caller removes it.
function CrawlerService.spawnForTest(position: Vector3, target: Vector3): Model
	local crawler = spawnCrawler(position)
	crawler.root:SetAttribute("TestTarget", target)
	return crawler.model
end

-- Test only: LoadHarness gets the scheduler's own milliseconds per tick
-- (the parallel work is not in it). Pass nil to stop.
function CrawlerService.setProbe(callback: ((ms: number) -> ())?)
	probe = callback
end

-- How many crawlers the next drill starts with (RoundService, from
-- WaveCurve.waveSpec), at most MAX_CRAWLERS. A knocked-out crawler still
-- respawns one for one.
function CrawlerService.setWave(spec: WaveCurve.WaveSpec)
	wantCount = math.clamp(math.floor(spec.crawlers), 1, WaveCurve.MAX_CRAWLERS)
end

-- The round switches the crawlers on for a drill and off afterwards.
function CrawlerService.setActive(on: boolean)
	if on then
		if active then
			return
		end
		active = true
		-- Tests turn the crawler off so it cannot bite mid-check, the
		-- way they shorten the round. The game never sets this.
		if workspace:GetAttribute("TestNoCrawler") ~= true then
			-- The wave (m16) sets how many; they fan out around the spawn.
			for index = 1, wantCount do
				local angle = (index - 1) * math.pi * 2 / wantCount
				local offset = if wantCount > 1
					then Vector3.new(math.cos(angle), 0, math.sin(angle)) * 4
					else Vector3.zero
				spawnCrawler(spawnPosition + offset)
			end
		end
		return
	end
	active = false
	generation += 1
	for _, crawler in table.clone(crawlers) do
		remove(crawler)
	end
end

function CrawlerService.start(deps: { MapBuilder: { handles: () -> { crawlerSpawn: BasePart, yard: Folder } } })
	if not started then
		started = true
		local map = deps.MapBuilder.handles()
		spawnPosition = map.crawlerSpawn.Position
		container = map.yard
		Players.PlayerRemoving:Connect(function(player: Player)
			for _, crawler in crawlers do
				crawler.hits[player] = nil
			end
		end)

		-- SenseWorker is a Script beside this module. A copy under each
		-- Actor binds "Sense"; the original does nothing outside an Actor.
		local template = script.Parent:FindFirstChild("SenseWorker")
		if template ~= nil and template:IsA("Script") then
			local folder = Instance.new("Folder")
			folder.Name = "SenseActors"
			for index = 1, SENSE_ACTORS do
				local actor = Instance.new("Actor")
				actor.Name = "SenseActor" .. index
				template:Clone().Parent = actor
				actor.Parent = folder
				table.insert(senseActors, actor)
			end
			folder.Parent = ServerScriptService
		end

		RunService.Heartbeat:Connect(function(dt: number)
			sinceTick += dt
			if sinceTick >= Config.CRAWLER_TICK_SECONDS then
				sinceTick = 0
				schedule()
			end
		end)
	end
end

return CrawlerService
