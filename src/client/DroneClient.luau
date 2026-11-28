--!strict

-- The client half of the drone stream (m15). The server has no drone part:
-- it sends a few bytes ten times a second on the DroneStream
-- UnreliableRemoteEvent, one packet per player with the drones that player
-- can reach (DronePacket). This module keeps the last four snapshots of
-- each drone, draws the body (DroneVisual) 0.1 s in the past on
-- RenderStepped, and blends between the two snapshots around that moment
-- (DronePacket.interpolate). Without the delay the drone would jump ten
-- times a second.
--
-- The stream is unreliable and unordered: a packet can be lost or arrive
-- after a newer one. A lost packet is fine, the blend covers it; a packet
-- older than the newest one is dropped by its sequence number.
--
-- A drone's model is destroyed when no snapshot for it has arrived for
-- half a second (it left this player's range, or the server stopped
-- sending it), or when the server clears its health on the DroneState
-- folder (it was destroyed). The engine never streams out a model the
-- client built itself, so this module does it.
--
-- The body is created under Workspace.Yard as "Drone", tagged Drone with a
-- Root that carries StunnedUntil, so RotorClient and VfxClient treat it as
-- a drone. The swing sends seen(), the packet pair the last frame drew, so
-- the server can judge the swing where this player saw the drone.
--
-- Hit stop (m16): holdFor(seconds) keeps the drawn drone where it is for
-- that long, so a confirmed hit reads as contact. The packets keep
-- arriving meanwhile, and seen() keeps the held frame's pair, which is
-- what the player is looking at.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DronePacket = require(Shared:WaitForChild("DronePacket"))
local DroneVisual = require(Shared:WaitForChild("DroneVisual"))

local KEEP = 4
local TIMEOUT_SECONDS = 0.5

local DroneClient = {}

type Snapshot = DronePacket.Snapshot

type Track = {
	snapshots: { Snapshot },
	-- The seq of each snapshot, same order.
	seqs: { number },
	-- The drone hovers at a nearly constant height, so y is not blended.
	y: number,
	stunned: boolean,
	lastAt: number,
	body: DroneVisual.Body?,
	colors: { [BasePart]: Color3 },
}

export type Drawn = {
	-- The two packets the last frame blended and how far between them.
	older: number,
	newer: number,
	alpha: number,
	at: number,
}

local tracks: { [number]: Track } = {}
local lastSeq: number? = nil
-- When the last packet was accepted. After TIMEOUT_SECONDS of silence the
-- next packet is accepted whatever its seq: the server's counter keeps
-- running (and wraps) while this client hears nothing.
local lastAcceptedAt = 0
local lastDrawn: Drawn? = nil
local holdUntil = 0
local state: Instance? = nil
local started = false

-- True when seq is newer than last, counting the wrap at 65536.
function DroneClient.isNewer(seq: number, last: number?): boolean
	if last == nil then
		return true
	end
	local ahead = (seq - last) % 65536
	return ahead > 0 and ahead < 32768
end

local function yard(): Instance
	return workspace:FindFirstChild("Yard") or workspace
end

local function removeBody(track: Track)
	if track.body ~= nil then
		track.body.model:Destroy()
		track.body = nil
	end
end

local function ensureBody(track: Track, at: CFrame): DroneVisual.Body
	local current = track.body
	if current ~= nil and current.model.Parent ~= nil then
		return current
	end
	local built = DroneVisual.build(at)
	built.root:SetAttribute("StunnedUntil", 0)
	CollectionService:AddTag(built.root, "Drone")
	track.colors = DroneVisual.colors(built.model)
	built.model.Parent = yard()
	track.body = built
	return built
end

local function onPacket(packet: unknown)
	if typeof(packet) ~= "buffer" then
		return
	end
	local ok, seq, drones = pcall(DronePacket.unpack, packet)
	if not ok then
		return
	end
	if lastSeq ~= nil and os.clock() - lastAcceptedAt > TIMEOUT_SECONDS then
		lastSeq = nil
	end
	if not DroneClient.isNewer(seq, lastSeq) then
		return
	end
	lastSeq = seq
	lastAcceptedAt = os.clock()
	local now = os.clock()
	local center = DronePacket.YARD_CENTER
	for _, drone in drones do
		local track = tracks[drone.id]
		if track == nil then
			track = { snapshots = {}, seqs = {}, y = 4, stunned = false, lastAt = now, body = nil, colors = {} }
			tracks[drone.id] = track
		end
		track.lastAt = now
		track.stunned = drone.stunned
		track.y = drone.y + center.Y
		table.insert(track.snapshots, { t = now, x = drone.x + center.X, z = drone.z + center.Z, yaw = drone.yaw })
		table.insert(track.seqs, seq)
		if #track.snapshots > KEEP then
			table.remove(track.snapshots, 1)
			table.remove(track.seqs, 1)
		end
	end
end

-- The two packets around renderTime and the fraction between them. Before
-- the first or after the last snapshot the nearest one is held, as
-- DronePacket.interpolate does.
local function pairAt(track: Track, renderTime: number): Drawn?
	local snapshots, seqs = track.snapshots, track.seqs
	local count = #snapshots
	if count == 0 then
		return nil
	end
	if count == 1 or renderTime <= snapshots[1].t then
		return { older = seqs[1], newer = seqs[math.min(2, count)], alpha = 0, at = os.clock() }
	end
	if renderTime >= snapshots[count].t then
		return { older = seqs[count - 1], newer = seqs[count], alpha = 1, at = os.clock() }
	end
	for i = 1, count - 1 do
		local a, b = snapshots[i], snapshots[i + 1]
		if renderTime >= a.t and renderTime < b.t then
			return { older = seqs[i], newer = seqs[i + 1], alpha = (renderTime - a.t) / (b.t - a.t), at = os.clock() }
		end
	end
	return nil
end

local function render()
	local now = os.clock()
	local renderTime = now - Config.DRONE_INTERP_DELAY
	for id, track in tracks do
		local folder = state
		local health = if folder ~= nil then folder:GetAttribute(DroneVisual.healthAttribute(id)) else nil
		if now - track.lastAt > TIMEOUT_SECONDS or typeof(health) ~= "number" then
			removeBody(track)
			tracks[id] = nil
			continue
		end
		if now < holdUntil and track.body ~= nil and track.body.model.Parent ~= nil then
			continue
		end
		local at = DronePacket.interpolate(track.snapshots, renderTime)
		if at == nil then
			continue
		end
		local pivot = CFrame.new(at.x, track.y, at.z) * CFrame.Angles(0, math.rad(at.yaw), 0)
		local body = ensureBody(track, pivot)
		body.model:PivotTo(pivot)
		body.root:SetAttribute("StunnedUntil", if track.stunned then workspace:GetServerTimeNow() + 1 else 0)
		DroneVisual.paint(body, track.colors, track.stunned, health / Config.DRONE_MAX_HEALTH)
		lastDrawn = pairAt(track, renderTime)
	end
end

-- Keeps the drawn drone at its last position for `seconds` (hit stop).
function DroneClient.holdFor(seconds: number)
	if seconds > 0 then
		holdUntil = math.max(holdUntil, os.clock() + seconds)
	end
end

-- True while holdFor is keeping the drone still.
function DroneClient.holding(): boolean
	return os.clock() < holdUntil
end

-- The seq pair and blend fraction the last frame drew, or nil when no drone
-- has been drawn for half a second.
function DroneClient.lastDrawn(): Drawn?
	local drawn = lastDrawn
	if drawn == nil or os.clock() - drawn.at > TIMEOUT_SECONDS then
		return nil
	end
	return drawn
end

-- What Swing sends: the older packet's seq and the blend fraction, in the
-- form DroneService.sentTime reads (alpha is between that seq and the next
-- send). The client may have missed a packet between the pair, so the
-- fraction between the pair is turned into a position in sends first.
-- nil, nil when no drone is on screen.
function DroneClient.seen(): (number?, number?)
	local drawn = lastDrawn
	if drawn == nil or os.clock() - drawn.at > TIMEOUT_SECONDS then
		return nil, nil
	end
	local gap = (drawn.newer - drawn.older) % 65536
	local sends = drawn.alpha * gap
	local whole = math.floor(sends)
	return (drawn.older + whole) % 65536, sends - whole
end

-- The root of the drawn drone with the lowest id, for the damage number
-- and the client playtest.
function DroneClient.root(): BasePart?
	local bestId = math.huge
	local best: BasePart? = nil
	for id, track in tracks do
		if track.body ~= nil and id < bestId then
			bestId = id
			best = track.body.root
		end
	end
	return best
end

function DroneClient.start()
	if started then
		return
	end
	started = true
	-- The lobby has no drones and no stream, so wait off to the side.
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DroneStream")
		if not remote:IsA("UnreliableRemoteEvent") then
			warn("[DroneClient] DroneStream is not an UnreliableRemoteEvent")
			return
		end
		-- The lobby has no drones and no DroneState: stop quietly there.
		state = ReplicatedStorage:WaitForChild("DroneState", 30)
		if state == nil then
			return
		end
		remote.OnClientEvent:Connect(onPacket)
		RunService.RenderStepped:Connect(render)
	end)
end

return DroneClient
