--!strict

-- A ScreenGui laid out in pixels is the wrong size on a phone. UIScale
-- multiplies every child from the shorter side of the viewport, so the
-- same HUD fits a desktop monitor and a narrow touch screen. 720 is the
-- reference height. The scale stays between 0.65 and 1.4.

local UiScale = {}

function UiScale.attach(gui: ScreenGui)
	local uiScale = Instance.new("UIScale")
	uiScale.Name = "ResponsiveScale"
	uiScale.Parent = gui

	local function apply(camera: Camera)
		local size = camera.ViewportSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local shorter = math.min(size.X, size.Y)
		uiScale.Scale = math.clamp(shorter / 720, 0.65, 1.4)
	end

	local function bind(camera: Camera)
		apply(camera)
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			apply(camera)
		end)
	end

	local camera = workspace.CurrentCamera
	if camera then
		bind(camera)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local nextCamera = workspace.CurrentCamera
		if nextCamera then
			bind(nextCamera)
		end
	end)
end

return UiScale
