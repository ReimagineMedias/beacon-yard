--!strict
-- Server authority: a drone is a table the server moves on Heartbeat, not
-- a part. It has a position, a yaw, health and a stun time, and no
-- instance in Workspace, so nothing replicates every frame. Clients do not
-- submit a position. Stun, health, shield charges, and touch damage are
-- server state. A wrench can only hurt a drone through damageFromWrench
-- after CombatService has accepted the swing.
--
-- What clients see (m15):
--   * Ten times a second sendSnapshots packs the drones a player can reach
--     (DronePacket) and sends one packet per player on the DroneStream
--     UnreliableRemoteEvent. Relevance picks the recipients per drone, by
--     zone and distance, with a different enter and leave range so a
--     player on the edge does not make the drone pop in and out.
--   * Each client draws its own body (DroneClient) a moment in the past,
--     between two packets. The rotors spin there (RotorClient).
--   * Health changes rarely, so it is an attribute on the DroneState
--     folder in ReplicatedStorage: "Health" for drone 1, "Health2" and
--     "Health3" for the others (DroneVisual.healthAttribute).
--
-- Lag compensation (m15). Each drone keeps where it was over the last
-- second (RewindBuffer), and the server records when it sent each packet,
-- so CombatService can turn the packet the swinger was drawing (seq and
-- blend fraction) into a server time with sentTime and check the swing
-- against where the drone was on that player's screen, not where it is now.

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
local Config = require(sharedFolder:WaitForChild("Config"))
local DroneVisual = require(sharedFolder:WaitForChild("DroneVisual"))
local DronePacket = require(sharedFolder:WaitForChild("DronePacket"))
local RewindBuffer = require(sharedFolder:WaitForChild("RewindBuffer"))
local WaveCurve = require(sharedFolder:WaitForChild("WaveCurve"))
local Relevance = require(sharedFolder:WaitForChild("Relevance"))
local ZoneLayout = require(sharedFolder:WaitForChild("ZoneLayout"))
local NetMeter = require(script.Parent.NetMeter)
local PlayerScopes = require(script.Parent.PlayerScopes)
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
	getUnreliable: (name: string) -> UnreliableRemoteEvent,
}

type FeedbackKind = Types.FeedbackKind

export type Drone = {
	id: number,
	position: Vector3,
	-- Degrees, 0 to 360, the way the client turns the body (see moveDrone).
	yaw: number,
	health: number,
	-- workspace:GetServerTimeNow() until which the drone is stunned.
	stunnedUntil: number,
	hits: { [Player]: number },
	history: RewindBuffer.History,
	-- UserIds that received the last snapshot (Relevance hysteresis).
	recipients: { [number]: boolean },
}

-- Contract distances that are not keys in Shared.Config.
local HOVER_Y = 4
local STOP_DISTANCE = 3
local RESPAWN_SECONDS = 3
-- The most drones at once: WaveCurve caps a wave at three.
local MAX_COUNT = WaveCurve.MAX_DRONES
-- Where each drone starts, sideways from the spawn point.
local SPAWN_SIDEWAYS = { 0, -8, 8 }
-- The wrench hits a drone when the swing passes within this many studs of
-- its centre.
local HIT_RADIUS = 2
local SEND_INTERVAL = 1 / Config.DRONE_STREAM_HZ
-- How many sends sentTime remembers.
local SENT_SLOTS = 64
-- Anchored parts moved with PivotTo do not fire Touched, and a drone has no
-- part at all. The server measures distance instead, which is also harder
-- for a client to fake.
local TOUCH_RADIUS = 3.4

local DroneService = {}
DroneService.deps = { "MapBuilder", "NetMeter", "PlayerScopes", "Remotes" }

local started = false
local active = false
-- Live drones by id; a slot is nil while its drone waits to respawn.
local drones: { [number]: Drone } = {}
local count = 1
local respawnGeneration = 0
local spawnPosition = Vector3.new(0, HOVER_Y, 18)
local state: Folder? = nil
-- Studs per second; the wave (m16) sets it through setWave.
local droneSpeed = Config.DRONE_SPEED
local sendClock = 0
local seq = 0
-- When each send happened, by seq % SENT_SLOTS, and which seq owns the slot.
local sentAt: { [number]: number } = {}
local sentSeq: { [number]: number } = {}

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

local function isStunned(drone: Drone): boolean
	return workspace:GetServerTimeNow() < drone.stunnedUntil
end

-- The living drones in id order.
local function liveDrones(): { Drone }
	local list: { Drone } = {}
	for id = 1, MAX_COUNT do
		local drone = drones[id]
		if drone ~= nil then
			table.insert(list, drone)
		end
	end
	return list
end

-- The blockout zone whose floor is nearest this position, so a player
-- standing in a doorway still counts as in a zone.
local function zoneOf(position: Vector3): string
	local best = ZoneLayout.START_ZONE
	local bestGap = math.huge
	for _, zone in ZoneLayout.zones do
		local dx = math.max(zone.minX - position.X, 0, position.X - zone.maxX)
		local dz = math.max(zone.minZ - position.Z, 0, position.Z - zone.maxZ)
		local gap = math.sqrt(dx * dx + dz * dz)
		if gap < bestGap then
			bestGap = gap
			best = zone.id
		end
	end
	return best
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

local function touchNearby(drone: Drone)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if character and rootPart and rootPart:IsA("BasePart") then
			local offset = rootPart.Position - drone.position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= TOUCH_RADIUS and math.abs(offset.Y) < 6 then
				applyTouch(drone, character)
			end
		end
	end
end

-- Health changes rarely, so clients read it from an attribute (nil clears).
local function publishHealth(id: number, health: number?)
	local folder = state
	if folder ~= nil then
		folder:SetAttribute(DroneVisual.healthAttribute(id), if health ~= nil then math.max(0, health) else nil)
	end
end

local function clearDrone(id: number)
	drones[id] = nil
	publishHealth(id, nil)
end

local function spawnDrone(id: number)
	local sideways = SPAWN_SIDEWAYS[id] or 0
	local drone: Drone = {
		id = id,
		position = spawnPosition + Vector3.new(sideways, 0, 0),
		yaw = 0,
		health = Config.DRONE_MAX_HEALTH,
		stunnedUntil = 0,
		hits = {},
		history = RewindBuffer.new(),
		recipients = {},
	}
	drones[id] = drone
	publishHealth(id, drone.health)
end

local function stun(drone: Drone)
	drone.stunnedUntil = workspace:GetServerTimeNow() + Config.STUN_SECONDS
end

local function destroyAndMaybeRespawn(id: number)
	feedbackAll("hit", nil)
	clearDrone(id)
	local generation = respawnGeneration
	task.delay(RESPAWN_SECONDS, function()
		if generation ~= respawnGeneration or not active or id > count or drones[id] ~= nil then
			return
		end
		spawnDrone(id)
	end)
end

-- Returns true when this hit destroyed the drone. No id means the first
-- living drone.
local function applyDamage(amount: number, id: number?): boolean
	local drone = if id ~= nil then drones[id] else liveDrones()[1]
	if drone == nil then
		return false
	end

	stun(drone)
	drone.health -= amount
	publishHealth(drone.id, drone.health)
	if drone.health <= 0 then
		destroyAndMaybeRespawn(drone.id)
		return true
	end
	return false
end

function DroneService.damageFromWrench(amount: number, id: number?): boolean
	return applyDamage(amount, id)
end

function DroneService.damage(amount: number, id: number?): boolean
	return applyDamage(amount, id)
end

-- The same chase maths as m14, on the table instead of a part. The yaw is
-- the angle CFrame.Angles(0, yaw, 0) needs to look along the chase
-- direction: it looks along (-sin yaw, 0, -cos yaw).
local function moveDrone(drone: Drone, dt: number)
	local pos = Vector3.new(drone.position.X, HOVER_Y, drone.position.Z)
	local target = nearestLivingRoot(pos)
	if target then
		local flat = Vector3.new(target.Position.X - pos.X, 0, target.Position.Z - pos.Z)
		local distance = flat.Magnitude
		if distance > STOP_DISTANCE then
			local travel = math.min(droneSpeed * dt, distance - STOP_DISTANCE)
			local direction = flat.Unit
			pos += direction * travel
			drone.yaw = math.deg(math.atan2(-direction.X, -direction.Z)) % 360
		end
	end
	drone.position = pos
end

-- Sends the drones each player can reach, ten times a second. One packet
-- per player, holding only the drones whose recipient set lists them; a
-- player who can reach none gets nothing (their client drops a drone it
-- has not heard of for half a second).
local function sendSnapshots(dt: number)
	sendClock += dt
	if sendClock < SEND_INTERVAL then
		return
	end
	-- Subtract, do not reset, so the leftover keeps the average at 10 Hz;
	-- after a long stall do not catch up with a burst.
	sendClock = math.min(sendClock - SEND_INTERVAL, SEND_INTERVAL)

	seq = (seq + 1) % 65536
	local now = workspace:GetServerTimeNow()
	sentAt[seq % SENT_SLOTS] = now
	sentSeq[seq % SENT_SLOTS] = seq

	local list = liveDrones()
	if #list == 0 then
		return
	end

	local viewers: { Relevance.Viewer } = {}
	local byId: { [number]: Player } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if rootPart ~= nil and rootPart:IsA("BasePart") then
			table.insert(
				viewers,
				{ id = player.UserId, position = rootPart.Position, zone = zoneOf(rootPart.Position) }
			)
			byId[player.UserId] = player
		end
	end

	for _, drone in list do
		local entity: Relevance.Entity = { position = drone.position, zone = zoneOf(drone.position) }
		drone.recipients = Relevance.recipients(entity, viewers, ZoneLayout.links, drone.recipients)
	end

	local remote = Remotes.getUnreliable("DroneStream")
	for _, viewer in viewers do
		local packed: { DronePacket.Drone } = {}
		for _, drone in list do
			if drone.recipients[viewer.id] then
				local position = drone.position - DronePacket.YARD_CENTER
				table.insert(packed, {
					id = drone.id,
					x = position.X,
					y = position.Y,
					z = position.Z,
					yaw = drone.yaw,
					stunned = now < drone.stunnedUntil,
				})
			end
		end
		local player: Player? = byId[viewer.id]
		if #packed > 0 and player ~= nil then
			local packet = DronePacket.pack(seq, packed)
			remote:FireClient(player, packet)
			NetMeter.sent("DroneStream", buffer.len(packet), 1)
		end
	end
end

local function stepDrones(dt: number)
	local now = workspace:GetServerTimeNow()
	if active then
		for _, drone in liveDrones() do
			if not isStunned(drone) then
				moveDrone(drone, dt)
			end
			touchNearby(drone)
			RewindBuffer.push(drone.history, now, drone.position)
		end
	end
	debug.profilebegin("DroneStream")
	sendSnapshots(dt)
	debug.profileend()
end

-- The live drones, id order. The playtests read health and position from
-- these tables; they are the server's own, so do not change them.
function DroneService.drones(): { Drone }
	return liveDrones()
end

-- The first living drone, or nil while there is none.
function DroneService.first(): Drone?
	return liveDrones()[1]
end

-- Each living drone's position history by id, for CombatService.
function DroneService.histories(): { [number]: RewindBuffer.History }
	local result: { [number]: RewindBuffer.History } = {}
	for _, drone in liveDrones() do
		result[drone.id] = drone.history
	end
	return result
end

-- The server time at which a client was drawing the drone: seq is the older
-- packet it blended, alpha how far it was towards the next one (0 to 1).
-- nil for anything that is not a finite number, an alpha outside 0 to 1, a
-- seq older than the last 64 sends, or an alpha past the newest send.
function DroneService.sentTime(seqValue: unknown, alpha: unknown): number?
	if typeof(seqValue) ~= "number" or typeof(alpha) ~= "number" then
		return nil
	end
	if seqValue ~= seqValue or alpha ~= alpha or math.abs(seqValue) == math.huge or math.abs(alpha) == math.huge then
		return nil
	end
	if alpha < 0 or alpha > 1 or seqValue ~= math.floor(seqValue) then
		return nil
	end
	local slot = seqValue % SENT_SLOTS
	local older = sentAt[slot]
	if older == nil or sentSeq[slot] ~= seqValue then
		return nil
	end
	local nextSeq = (seqValue + 1) % 65536
	local newer = sentAt[nextSeq % SENT_SLOTS]
	if newer == nil or sentSeq[nextSeq % SENT_SLOTS] ~= nextSeq then
		-- The newest send has no later one to blend towards.
		return if alpha == 0 then older else nil
	end
	return older + (newer - older) * alpha
end

-- The wave for the next drill (RoundService, from WaveCurve.waveSpec): how
-- many drones, 1 to MAX_DRONES, and their speed, at most MAX_DRONE_SPEED and
-- always below the walk speed, so a player can outrun them. If the drill is
-- running, extra drones appear at once and fewer removes the highest ids.
function DroneService.setWave(spec: WaveCurve.WaveSpec)
	droneSpeed = math.clamp(math.min(spec.droneSpeed, WaveCurve.MAX_DRONE_SPEED), 1, Config.WALK_SPEED - 0.5)
	count = math.clamp(math.floor(spec.drones), 1, MAX_COUNT)
	if not active then
		return
	end
	for id = 1, MAX_COUNT do
		if id > count then
			clearDrone(id)
		elseif drones[id] == nil then
			spawnDrone(id)
		end
	end
end

-- The radius CombatService tests a swing against, in studs.
DroneService.HIT_RADIUS = HIT_RADIUS

-- The round switches the drones on for a drill and off afterwards.
function DroneService.setActive(on: boolean)
	if on then
		if active then
			return
		end
		active = true
		for id = 1, count do
			spawnDrone(id)
		end
		return
	end
	active = false
	respawnGeneration += 1
	for id = 1, MAX_COUNT do
		clearDrone(id)
	end
end

local function onPlayerAdded(player: Player)
	PlayerScopes.For(player):Add(function()
		for _, drone in drones do
			drone.hits[player] = nil
		end
	end)
end

-- init: the folder clients read health from. It does not yield.
function DroneService.init()
	local existing = ReplicatedStorage:FindFirstChild("DroneState")
	if existing ~= nil and existing:IsA("Folder") then
		state = existing
		return
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DroneState"
	folder.Parent = ReplicatedStorage
	state = folder
end

function DroneService.start(deps: { MapBuilder: { handles: () -> { droneSpawn: BasePart } } })
	if not started then
		started = true
		local spawnPart = deps.MapBuilder.handles().droneSpawn
		spawnPosition = Vector3.new(spawnPart.Position.X, HOVER_Y, spawnPart.Position.Z)

		Players.PlayerAdded:Connect(onPlayerAdded)
		for _, player in Players:GetPlayers() do
			onPlayerAdded(player)
		end

		RunService.Heartbeat:Connect(function(dt: number)
			debug.setmemorycategory("DroneService")
			debug.profilebegin("DroneService")
			stepDrones(dt)
			debug.profileend()
			debug.resetmemorycategory()
		end)
	end
end

return DroneService
