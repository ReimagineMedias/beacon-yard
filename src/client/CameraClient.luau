--!strict
-- Client camera changes are not gameplay. FieldOfView lives on this
-- player's CurrentCamera, and the server is never told. Q (Y on a
-- gamepad, Zoom on a phone) tweens the local view between 70 and 50. With
-- reduced motion on, the view jumps instead of tweening.
--
-- shake(amplitude) is the hit shake (m16): a short nudge of
-- Humanoid.CameraOffset that dies away exponentially (FeelRules.shakeEnvelope)
-- on RenderStepped. With reduced motion on it is zero, and it reads the
-- setting every frame, so turning it on mid-shake stops the shake at once.
-- https://create.roblox.com/docs/en-us/workspace/camera

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Accessibility = require(script.Parent.Accessibility)
local Controls = require(script.Parent.Controls)

local FeelRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FeelRules"))

local CameraClient = {}

local WIDE_FOV = 70
local NARROW_FOV = 50
local FOV_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHAKE_SECONDS = 0.35

local narrow = false
local activeTween: Tween? = nil

local random = Random.new()
local shakeAmplitude = 0
local shakeStarted = 0
local shakeConnection: RBXScriptConnection? = nil

local function localHumanoid(): Humanoid?
	local player = Players.LocalPlayer
	local character = if player then player.Character else nil
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function stopShake()
	shakeAmplitude = 0
	if shakeConnection ~= nil then
		shakeConnection:Disconnect()
		shakeConnection = nil
	end
	local humanoid = localHumanoid()
	if humanoid ~= nil then
		humanoid.CameraOffset = Vector3.zero
	end
end

-- A short, decaying camera nudge. A new shake replaces one still running.
function CameraClient.shake(amplitude: number)
	if amplitude <= 0 or Accessibility.reducedMotion() or localHumanoid() == nil then
		return
	end
	shakeAmplitude = amplitude
	shakeStarted = os.clock()
	if shakeConnection ~= nil then
		return
	end
	shakeConnection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - shakeStarted
		local size = FeelRules.shakeEnvelope(shakeAmplitude, elapsed, Accessibility.reducedMotion())
		local humanoid = localHumanoid()
		if humanoid == nil or elapsed >= SHAKE_SECONDS or size <= 0.001 then
			stopShake()
			return
		end
		humanoid.CameraOffset = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), 0) * size
	end)
end

local function tweenFieldOfView(camera: Camera, fieldOfView: number)
	if activeTween ~= nil then
		activeTween:Cancel()
		activeTween = nil
	end
	if Accessibility.reducedMotion() then
		camera.FieldOfView = fieldOfView
		return
	end
	local tween = TweenService:Create(camera, FOV_TWEEN, { FieldOfView = fieldOfView })
	activeTween = tween
	tween:Play()
end

function CameraClient.start()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		narrow = false
		if activeTween ~= nil then
			activeTween:Cancel()
			activeTween = nil
		end
	end)

	local function onZoom(
		_actionName: string,
		state: Enum.UserInputState,
		_input: InputObject
	): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local camera = workspace.CurrentCamera
		if camera == nil then
			return Enum.ContextActionResult.Sink
		end
		narrow = not narrow
		tweenFieldOfView(camera, if narrow then NARROW_FOV else WIDE_FOV)
		return Enum.ContextActionResult.Sink
	end

	Controls.bind("CameraFieldOfView", onZoom)
end

return CameraClient
