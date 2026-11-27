--!strict

-- Input is a request. When the wrench activates, this reads a mouse ray
-- (or the camera look vector) and fires Swing with an origin and a unit
-- direction, plus (m15) the packet pair the drone was drawn from: the
-- older packet's seq and the blend fraction (DroneClient.seen). It never
-- calls TakeDamage. The server checks that the wrench is equipped, that
-- the origin is near the head, and whether the swing hit a target where
-- this player saw it.
--
-- The swing itself is an Animation you author in the Animation Editor
-- (Ids.WRENCH_SWING_ANIMATION). A KeyframeMarker named Impact sits on the
-- contact frame, and GetMarkerReachedSignal("Impact") puts the spark on
-- that exact frame. With the id at 0 there is no animation, so the spark
-- fires a short, fixed time after the input instead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Controls = require(script.Parent.Controls)
local DroneClient = require(script.Parent.DroneClient)
local VfxClient = require(script.Parent.VfxClient)

local ORIGIN_LIMIT = 8

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local configModule = sharedFolder:WaitForChild("Config")
if not configModule:IsA("ModuleScript") then
	error("Shared.Config is not a ModuleScript")
end
local Config = require(configModule) :: {
	WRENCH_RANGE: number,
	WRENCH_IMPACT_MARKER: string,
	SWING_IMPACT_FALLBACK_SECONDS: number,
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

function CombatClient.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("CombatClient must run on the client")
	end

	local swing = remoteEvent("Swing")
	local bound: { [Tool]: boolean } = {}

	if Ids.asset(Ids.WRENCH_SWING_ANIMATION) == nil then
		warn("[Ids] WRENCH_SWING_ANIMATION is 0, so the wrench swings without an animation.")
	end

	-- The spark goes on the wrench head when there is one, else the hand.
	local function impact(character: Model)
		local tool = character:FindFirstChild("Wrench")
		local handle = if tool ~= nil then tool:FindFirstChild("Handle") else nil
		if handle ~= nil and handle:IsA("BasePart") then
			VfxClient.burst(handle.Position, "impact")
			return
		end
		local head = headPosition(character)
		if head ~= nil then
			VfxClient.burst(head, "impact")
		end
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
		track:GetMarkerReachedSignal(Config.WRENCH_IMPACT_MARKER):Connect(function()
			impact(character)
		end)
		tracks[animator] = track
		animator.Destroying:Connect(function()
			tracks[animator] = nil
		end)
		return track
	end

	local function playSwing(character: Model)
		local track = swingTrack(character)
		if track ~= nil then
			track:Play(0.05)
			return
		end
		task.delay(Config.SWING_IMPACT_FALLBACK_SECONDS, impact, character)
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
