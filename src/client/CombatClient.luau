--!strict

-- Input is a request. When the wrench activates, this reads a mouse ray
-- (or the camera look vector) and fires Swing with an origin and a unit
-- direction. It never calls TakeDamage. The server checks that the
-- wrench is equipped, that the origin is near the head, and whether
-- the ray actually hit the drone.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ORIGIN_LIMIT = 8

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local configModule = sharedFolder:WaitForChild("Config")
if not configModule:IsA("ModuleScript") then
	error("Shared.Config is not a ModuleScript")
end
local Config = require(configModule) :: {
	WRENCH_RANGE: number,
}
local idsModule = sharedFolder:WaitForChild("Ids")
if not idsModule:IsA("ModuleScript") then
	error("Shared.Ids is not a ModuleScript")
end
local Ids = require(idsModule) :: {
	WRENCH_ANIMATION_ID: number,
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

	if Ids.asset(Ids.WRENCH_ANIMATION_ID) == nil then
		warn("[Ids] WRENCH_ANIMATION_ID is 0, so the wrench swings without an animation.")
	end

	local swingTrack: AnimationTrack? = nil

	local function playSwing(character: Model)
		local animationId = Ids.asset(Ids.WRENCH_ANIMATION_ID)
		if animationId == nil then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil then
			return
		end
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator == nil then
			local created = Instance.new("Animator")
			created.Parent = humanoid
			animator = created
		end
		if swingTrack == nil then
			local animation = Instance.new("Animation")
			animation.AnimationId = animationId
			local loaded, track = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if not loaded or typeof(track) ~= "Instance" then
				return
			end
			swingTrack = track :: AnimationTrack
		end
		swingTrack:Play(0.05, 1, 1.35)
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
		swing:FireServer(origin, direction)
	end

	ContextActionService:BindAction(
		"WrenchSwing",
		function(_name: string, state: Enum.UserInputState, _input: InputObject)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			fireSwing()
			return Enum.ContextActionResult.Sink
		end,
		true,
		Enum.KeyCode.F,
		Enum.KeyCode.ButtonR2
	)
	ContextActionService:SetTitle("WrenchSwing", "Swing")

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
