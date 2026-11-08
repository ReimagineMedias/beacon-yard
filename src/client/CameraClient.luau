--!strict
-- Client camera changes are not gameplay. FieldOfView lives on this
-- player's CurrentCamera, and the server is never told. Q (Y on a
-- gamepad, Zoom on a phone) tweens the local view between 70 and 50. With
-- reduced motion on, the view jumps instead of tweening.
-- https://create.roblox.com/docs/en-us/workspace/camera

local TweenService = game:GetService("TweenService")

local Accessibility = require(script.Parent.Accessibility)
local Controls = require(script.Parent.Controls)

local CameraClient = {}

local WIDE_FOV = 70
local NARROW_FOV = 50
local FOV_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local narrow = false
local activeTween: Tween? = nil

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
