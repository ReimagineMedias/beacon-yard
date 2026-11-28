--!strict

-- Input is a request. When the wrench activates, this reads a mouse ray
-- (or the camera look vector) and fires Swing with an origin and a unit
-- direction, plus (m15) the packet pair the drone was drawn from: the
-- older packet's seq and the blend fraction (DroneClient.seen). It never
-- calls TakeDamage. The server checks that the wrench is equipped, that
-- the origin is near the head, and whether the swing hit a target where
-- this player saw it.
--
-- The swing is an Animation you author in the Animation Editor
-- (Ids.WRENCH_SWING_ANIMATION). With the id at 0 (no uploaded animation)
-- the client turns Tool.Grip through a short arc instead (SwingArc: wind-up,
-- strike, return, timed in Config.SWING_PROCEDURAL_*), driven from
-- RenderStepped on its own clock so a hit stop can pause it. A Grip change
-- made on the client stays on that client (see Other players' swings below).
-- Either way a Trail on the wrench Handle shows for the swing's
-- length (none under Reduced motion). A swing makes no sparks: only a
-- confirmed hit does, so a miss reads as a miss.
--
-- Other players' swings (m16). A Grip change made on one client stays on
-- that client, so the server relays each accepted swing (SwingSeen, with
-- the swinger) to everyone else, but only while the procedural arc is in
-- use. Each viewer plays the same SwingArc on that player's Wrench, with
-- the viewer's own Reduced motion setting (a smaller arc), and puts the
-- Grip back after. A newer arc on the same tool restarts it. There is no
-- trail and no spark: sparks stay on HitConfirm, which only the swinger
-- gets.
--
-- Hit feel (m16). The server sends HitConfirm only for a hit it accepted:
-- an id, where the wrench landed, the damage and the target tag. FeelRules
-- (the game-feel challenge, finished) turns that into a plan, and
-- CombatClient.confirm plays it:
--
--   sparks        VfxClient.burst "hit" at the exact hit position
--   hit stop      for 60 ms the swing holds still (the animation's
--                 AdjustSpeed(0), or the procedural swing's clock), the drone
--                 stays where it is drawn (DroneClient.holdFor) and the
--                 target flashes white (a Highlight on the drone, or on the
--                 nearest Crawler within 8 studs of the hit)
--   camera shake  CameraClient.shake: 0.45 on a Drone, 0.3 on a Crawler
--   damage popup  "-34" rising from the exact hit position
--
-- The layered clang is SoundClient's, on the hit sound. Under the Reduced
-- motion setting the plan has no hit stop and no shake; the popup, the
-- reduced sparks and the sound stay, so the hit is still clear. The same
-- hit id never plays twice.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local CameraClient = require(script.Parent.CameraClient)
local Controls = require(script.Parent.Controls)
local DroneClient = require(script.Parent.DroneClient)
local VfxClient = require(script.Parent.VfxClient)

local ORIGIN_LIMIT = 8
local NUMBER_SECONDS = 0.7
local FLASH_RADIUS = 8
local CRAWLER_TAG = "Crawler"

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(sharedFolder:WaitForChild("Signal"))
local FeelRules = require(sharedFolder:WaitForChild("FeelRules"))
local SwingArc = require(sharedFolder:WaitForChild("SwingArc"))
local configModule = sharedFolder:WaitForChild("Config")
if not configModule:IsA("ModuleScript") then
	error("Shared.Config is not a ModuleScript")
end
local Config = require(configModule) :: {
	WRENCH_RANGE: number,
	SWING_PROCEDURAL_WINDUP: number,
	SWING_PROCEDURAL_STRIKE: number,
	SWING_PROCEDURAL_RETURN: number,
	SWING_PROCEDURAL_ARC_DEGREES: number,
	SWING_PROCEDURAL_REDUCED_ARC_DEGREES: number,
}
local idsModule = sharedFolder:WaitForChild("Ids")
if not idsModule:IsA("ModuleScript") then
	error("Shared.Ids is not a ModuleScript")
end
local Ids = require(idsModule) :: {
	WRENCH_SWING_ANIMATION: number,
	asset: (id: number) -> string?,
}

local CombatClient = {}

local function remoteEvent(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local child = folder:WaitForChild(name)
	if not child:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return child
end

local function unitOrNil(vector: Vector3): Vector3?
	if vector.Magnitude < 1e-4 then
		return nil
	end
	return vector.Unit
end

local function headPosition(character: Model): Vector3?
	local head = character:FindFirstChild("Head")
	if head ~= nil and head:IsA("BasePart") then
		return head.Position
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function aim(character: Model, camera: Camera): (Vector3?, Vector3?)
	local headPos = headPosition(character)
	if headPos == nil then
		return nil, nil
	end

	if not UserInputService.MouseEnabled then
		local look = unitOrNil(camera.CFrame.LookVector)
		if look == nil then
			return nil, nil
		end
		return headPos, look
	end

	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local direction = unitOrNil(ray.Direction)
	if direction == nil then
		local look = unitOrNil(camera.CFrame.LookVector)
		if look == nil then
			return nil, nil
		end
		return headPos, look
	end

	-- The server drops an origin more than 8 studs from the head.
	-- Keep the origin on the mouse ray, at the point nearest the head.
	local along = (headPos - ray.Origin):Dot(direction)
	local closest = ray.Origin + direction * math.max(along, 0)
	if (closest - headPos).Magnitude <= ORIGIN_LIMIT then
		return closest, direction
	end

	local target = ray.Origin + direction * (math.max(along, 0) + Config.WRENCH_RANGE)
	local fromHead = unitOrNil(target - headPos)
	if fromHead == nil then
		return headPos, direction
	end
	return headPos, fromHead
end

-- The swing track playing now, so a hit can hold it for hit stop (m16).
local lastTrack: AnimationTrack? = nil
local tracker = FeelRules.newTracker()

-- Fires each time the player swings (FtueClient cancels its wrench hint).
CombatClient.swung = Signal.new() :: Signal.Signal<>

local function activeTrack(): AnimationTrack?
	local track = lastTrack
	if track ~= nil and track.IsPlaying then
		return track
	end
	return nil
end

local swingTiming: SwingArc.Timing = {
	windUp = Config.SWING_PROCEDURAL_WINDUP,
	strike = Config.SWING_PROCEDURAL_STRIKE,
	recover = Config.SWING_PROCEDURAL_RETURN,
}
local SWING_SECONDS = SwingArc.duration(swingTiming)

-- The procedural swings playing now (no animation id), one per tool: the
-- tool, its resting Grip, the arc, its own clock, and whether it is this
-- player's own swing. The clock stands still while a hit stop holds it,
-- which os.clock() alone could not do. Only the local player's own swing
-- is held: a hit stop is this player's hit.
type ProceduralSwing = { tool: Tool, rest: CFrame, arc: number, clock: number, own: boolean }
local procedurals: { [Tool]: ProceduralSwing } = {}
local proceduralPausedUntil = 0

local function stepProcedural(dt: number)
	for tool, swing in procedurals do
		if tool.Parent == nil then
			procedurals[tool] = nil
		elseif not (swing.own and os.clock() < proceduralPausedUntil) then
			swing.clock += dt
			if swing.clock >= SWING_SECONDS then
				tool.Grip = swing.rest
				procedurals[tool] = nil
			else
				tool.Grip = swing.rest * CFrame.Angles(SwingArc.angle(swingTiming, swing.arc, swing.clock), 0, 0)
			end
		end
	end
end

local function startProcedural(tool: Tool, own: boolean)
	local current = procedurals[tool]
	-- A swing begun mid-swing restarts the clock from the same rest Grip,
	-- so arcs never pile up on one tool.
	local rest = if current ~= nil then current.rest else tool.Grip
	local degrees = if Accessibility.reducedMotion()
		then Config.SWING_PROCEDURAL_REDUCED_ARC_DEGREES
		else Config.SWING_PROCEDURAL_ARC_DEGREES
	procedurals[tool] = { tool = tool, rest = rest, arc = math.rad(degrees), clock = 0, own = own }
end

-- Plays the relayed arc on the Wrench in `character`, with this viewer's
-- own Reduced motion setting. No trail, no sparks. Returns true when an
-- arc started (false when the character holds no Wrench).
function CombatClient.playSeen(character: Model): boolean
	local tool = character:FindFirstChild("Wrench")
	if tool == nil or not tool:IsA("Tool") then
		return false
	end
	startProcedural(tool, false)
	return true
end

-- SwingSeen(swinger): another player's accepted swing. Anything that is
-- not another Player is dropped.
function CombatClient.swingSeen(swinger: unknown): boolean
	if typeof(swinger) ~= "Instance" or not swinger:IsA("Player") or swinger == Players.LocalPlayer then
		return false
	end
	local character = swinger.Character
	if character == nil then
		return false
	end
	return CombatClient.playSeen(character)
end

-- A white flash on what was hit: the drawn drone, or the nearest Crawler
-- within FLASH_RADIUS studs of the hit. Gone when the hit stop ends.
local function flashTarget(position: Vector3, target: string?, seconds: number)
	local model: Instance? = nil
	if target == "Drone" then
		local root = DroneClient.root()
		model = if root ~= nil then root.Parent else nil
	elseif target == "Crawler" then
		local nearest = FLASH_RADIUS
		for _, tagged in CollectionService:GetTagged(CRAWLER_TAG) do
			if tagged:IsA("BasePart") then
				local distance = (tagged.Position - position).Magnitude
				if distance <= nearest then
					nearest = distance
					model = tagged:FindFirstAncestorOfClass("Model") or tagged
				end
			elseif tagged:IsA("Model") then
				local distance = (tagged:GetPivot().Position - position).Magnitude
				if distance <= nearest then
					nearest = distance
					model = tagged
				end
			end
		end
	end
	if model == nil then
		return
	end
	local flash = Instance.new("Highlight")
	flash.Name = "HitFlash"
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0.4
	flash.OutlineTransparency = 1
	flash.Adornee = model
	flash.Parent = model
	task.delay(seconds, function()
		flash:Destroy()
	end)
end

-- Hit stop: the swing holds still, the drone holds its drawn position and
-- the target flashes, all for `seconds`. Reduced motion has none (0).
local function hitStop(seconds: number, position: Vector3, target: string?)
	if seconds <= 0 then
		return
	end
	local track = activeTrack()
	if track ~= nil then
		track:AdjustSpeed(0)
		task.delay(seconds, function()
			track:AdjustSpeed(1)
		end)
	end
	proceduralPausedUntil = os.clock() + seconds
	if target == "Drone" then
		DroneClient.holdFor(seconds)
	end
	flashTarget(position, target, seconds)
end

-- A short number that rises off the hit position and fades.
local function damagePopup(text: string, at: Vector3)
	local anchor = Instance.new("Part")
	anchor.Name = "DamageNumber"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = at
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(80, 36)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 214, 102)
	label.TextStrokeTransparency = 0.3
	label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	label.Parent = gui
	anchor.Parent = workspace
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - started) / NUMBER_SECONDS
		if t >= 1 then
			anchor:Destroy()
			if connection then
				connection:Disconnect()
			end
			return
		end
		anchor.Position = at + Vector3.new(0, t * 2, 0)
		label.TextTransparency = t * t
		label.TextStrokeTransparency = 0.3 + 0.7 * t
	end)
end

-- Plays one HitConfirm; returns the plan (for the client playtest), or nil
-- when the message is malformed. A repeated hit id plans nothing.
function CombatClient.confirm(
	hitId: unknown,
	position: unknown,
	damage: unknown,
	target: unknown
): FeelRules.FeedbackPlan?
	if typeof(hitId) ~= "number" or typeof(position) ~= "Vector3" or typeof(damage) ~= "number" then
		return nil
	end
	local result: FeelRules.ServerHitResult = {
		outcome = "hit",
		hitId = hitId,
		damage = damage,
		target = if target == "Drone" then "Drone" elseif target == "Crawler" then "Crawler" else nil,
	}
	local plan = FeelRules.planHitFeedback(tracker, result, Accessibility.reducedMotion())
	if not plan.playConfirm then
		return plan
	end
	VfxClient.burst(position, "hit")
	hitStop(plan.hitStopSeconds, position, result.target)
	CameraClient.shake(plan.shakeAmplitude)
	if plan.damageText ~= nil then
		damagePopup(plan.damageText, position)
	end
	return plan
end

function CombatClient.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("CombatClient must run on the client")
	end

	local swing = remoteEvent("Swing")
	remoteEvent("HitConfirm").OnClientEvent:Connect(CombatClient.confirm)
	remoteEvent("SwingSeen").OnClientEvent:Connect(CombatClient.swingSeen)
	local bound: { [Tool]: boolean } = {}

	if Ids.asset(Ids.WRENCH_SWING_ANIMATION) == nil then
		warn("[Ids] WRENCH_SWING_ANIMATION is 0, so the wrench swings without an animation.")
	end

	RunService.RenderStepped:Connect(stepProcedural)

	-- One Trail per wrench, built once: two Attachments at the ends of the
	-- Handle's longest side, and the Trail between them, off until a swing.
	local trails: { [Tool]: Trail } = {}
	local trailToken = 0

	local function trailFor(tool: Tool): Trail?
		local existing: Trail? = trails[tool]
		if existing ~= nil then
			return existing
		end
		local handle = tool:FindFirstChild("Handle")
		if handle == nil or not handle:IsA("BasePart") then
			return nil
		end
		local size = handle.Size
		local half = math.max(size.X, size.Y, size.Z) / 2
		local axis = if size.X >= size.Y and size.X >= size.Z
			then Vector3.xAxis
			elseif size.Y >= size.Z then Vector3.yAxis
			else Vector3.zAxis
		local head = Instance.new("Attachment")
		head.Name = "TrailHead"
		head.Position = axis * half
		head.Parent = handle
		local tail = Instance.new("Attachment")
		tail.Name = "TrailTail"
		tail.Position = -axis * half
		tail.Parent = handle
		local trail = Instance.new("Trail")
		trail.Name = "SwingTrail"
		trail.Attachment0 = head
		trail.Attachment1 = tail
		trail.Lifetime = 0.18
		trail.MinLength = 0.05
		trail.FaceCamera = true
		trail.LightEmission = 0.6
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 232, 170))
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Enabled = false
		trail.Parent = handle
		trails[tool] = trail
		tool.Destroying:Connect(function()
			trails[tool] = nil
		end)
		return trail
	end

	-- The trail shows for `seconds`; a newer swing keeps it on longer.
	local function showTrail(tool: Tool, seconds: number)
		if Accessibility.reducedMotion() then
			return
		end
		local trail = trailFor(tool)
		if trail == nil then
			return
		end
		trail.Enabled = true
		trailToken += 1
		local mine = trailToken
		task.delay(seconds, function()
			if trailToken == mine then
				trail.Enabled = false
			end
		end)
	end

	-- One track per Animator. A respawn brings a new Humanoid and a new
	-- Animator, so the old track is dropped with it.
	local tracks: { [Animator]: AnimationTrack } = {}

	local function swingTrack(character: Model): AnimationTrack?
		local animationId = Ids.asset(Ids.WRENCH_SWING_ANIMATION)
		if animationId == nil then
			return nil
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		-- The server creates the Animator, so animations played here
		-- replicate to the other players.
		local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass("Animator") else nil
		if animator == nil then
			return nil
		end
		local existing: AnimationTrack? = tracks[animator]
		if existing ~= nil then
			return existing
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = animationId
		local loaded, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not loaded or typeof(track) ~= "Instance" or not track:IsA("AnimationTrack") then
			return nil
		end
		tracks[animator] = track
		animator.Destroying:Connect(function()
			tracks[animator] = nil
		end)
		return track
	end

	local function playSwing(character: Model)
		local tool = character:FindFirstChild("Wrench")
		local wrench = if tool ~= nil and tool:IsA("Tool") then tool else nil
		local track = swingTrack(character)
		if track ~= nil then
			track:Play(0.05)
			lastTrack = track
			if wrench ~= nil then
				showTrail(wrench, if track.Length > 0 then track.Length else SWING_SECONDS)
			end
			return
		end
		-- No animation: turn the grip through the procedural arc.
		if wrench ~= nil then
			startProcedural(wrench, true)
			showTrail(wrench, SWING_SECONDS)
		end
	end

	local function fireSwing()
		local character = player.Character
		local camera = workspace.CurrentCamera
		if character == nil or camera == nil then
			return
		end
		local origin, direction = aim(character, camera)
		if origin == nil or direction == nil then
			return
		end
		playSwing(character)
		CombatClient.swung:Fire()
		local seenSeq, alpha = DroneClient.seen()
		if seenSeq ~= nil and alpha ~= nil then
			swing:FireServer(origin, direction, seenSeq, alpha)
		else
			swing:FireServer(origin, direction)
		end
	end

	-- F on a keyboard, R2 on a gamepad, and an on-screen Swing button on a
	-- phone. Clicking with the wrench out goes through Tool.Activated.
	Controls.bind("WrenchSwing", Controls.onPress(fireSwing))

	local function bind(tool: Tool)
		if bound[tool] then
			return
		end
		bound[tool] = true
		tool.Activated:Connect(fireSwing)
		tool.Destroying:Connect(function()
			bound[tool] = nil
		end)
	end

	local function watch(container: Instance)
		container.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Tool") and child.Name == "Wrench" then
				bind(child)
			end
		end)
		local found = container:FindFirstChild("Wrench")
		if found ~= nil and found:IsA("Tool") then
			bind(found)
		end
	end

	local backpack = player:WaitForChild("Backpack")
	watch(backpack)

	player.CharacterAdded:Connect(function(character: Model)
		watch(character)
	end)
	if player.Character ~= nil then
		watch(player.Character)
	end
end

return CombatClient
