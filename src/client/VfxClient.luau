--!strict

-- Particles are feedback, so they are local. The server already said
-- what happened on the Feedback remote; this client puts a short burst of
-- sparks where it happened: at your character for a coin, at the drone
-- for a hit, and at the wrench when the swing reaches its Impact frame.
-- ParticleEmitter:Emit spends a fixed count instead of a running Rate,
-- so a burst cannot keep going. Reduced motion keeps a small share of
-- each burst and slows the sparks. Counts live in Config.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Accessibility = require(script.Parent.Accessibility)

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local configModule = sharedFolder:WaitForChild("Config")
if not configModule:IsA("ModuleScript") then
	error("Shared.Config is not a ModuleScript")
end
local Config = require(configModule) :: {
	VFX_COIN_SPARKS: number,
	VFX_HIT_SPARKS: number,
	VFX_IMPACT_SPARKS: number,
	VFX_REDUCED_SHARE: number,
}

export type BurstKind = "coin" | "hit" | "impact"

type BurstStyle = {
	count: number,
	color: Color3,
	speed: number,
	size: number,
}

-- A particle texture that ships with Studio, so it needs no id.
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local LIFETIME = 0.6

local STYLES: { [BurstKind]: BurstStyle } = {
	coin = { count = Config.VFX_COIN_SPARKS, color = Color3.fromRGB(255, 214, 92), speed = 9, size = 0.5 },
	hit = { count = Config.VFX_HIT_SPARKS, color = Color3.fromRGB(255, 244, 214), speed = 14, size = 0.6 },
	impact = { count = Config.VFX_IMPACT_SPARKS, color = Color3.fromRGB(255, 170, 70), speed = 11, size = 0.4 },
}

local VfxClient = {}

local started = false

function VfxClient.burst(position: Vector3, kind: BurstKind)
	local style = STYLES[kind]
	local reduced = Accessibility.reducedMotion()

	-- An invisible anchored anchor part. Debris removes it after the
	-- last spark has faded.
	local anchor = Instance.new("Part")
	anchor.Name = "Vfx_" .. kind
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARK_TEXTURE
	emitter.Color = ColorSequence.new(style.color)
	emitter.LightEmission = 1
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(LIFETIME * 0.5, LIFETIME)
	emitter.Speed = NumberRange.new(if reduced then style.speed * 0.3 else style.speed * 0.6, style.speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, style.size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = anchor
	anchor.Parent = workspace

	local count = if reduced then math.max(1, math.floor(style.count * Config.VFX_REDUCED_SHARE)) else style.count
	emitter:Emit(count)
	Debris:AddItem(anchor, LIFETIME + 0.5)
end

local function characterPosition(): Vector3?
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function dronePosition(): Vector3?
	local yard = workspace:FindFirstChild("Yard")
	local drone = yard and yard:FindFirstChild("Drone")
	local root = drone and drone:FindFirstChild("Root")
	if root ~= nil and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

function VfxClient.start()
	if started then
		return
	end
	started = true

	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Feedback")
	if not remote:IsA("RemoteEvent") then
		error("Remotes.Feedback is not a RemoteEvent")
	end
	remote.OnClientEvent:Connect(function(kind: unknown)
		if kind == "coin" then
			local at = characterPosition()
			if at then
				VfxClient.burst(at, "coin")
			end
		elseif kind == "hit" then
			-- The drone may already be gone when it was the killing hit.
			local at = dronePosition() or characterPosition()
			if at then
				VfxClient.burst(at, "hit")
			end
		end
	end)
end

return VfxClient
