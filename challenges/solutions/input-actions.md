# Input, level 3: the Input Action System

Starts from `m14-ship`.

The check is `challenges/input-actions.luau`. Run it on the client during Play, the same way as `tests/client.luau`:

```lua
require(game.ReplicatedStorage.GameTests.challenges["input-actions"]).run(nil)
```

It looks for two `InputContext` instances in `ReplicatedStorage.Inputs`, the four actions with their keys and touch buttons, a menu context that sits above play, and no yard action left in `ContextActionService`. It is not part of the default suite.

## The idea

`ContextActionService:BindAction` is planned for deprecation. The Input Action System replaces each call with instances: an `InputContext` groups actions, an `InputAction` is one thing the player does, and each `InputBinding` under it is one way to do it. Every caller already goes through `Controls.bind`, so only `Controls.luau` and one handler change.

Three differences shape the code:

- `InputAction.Pressed` fires once per press, with no state argument, so there is no `Begin` check and no `Sink` or `Pass` to return.
- The system draws no touch button for you. A touch binding points its `UIButton` at a `GuiButton` you made. The buttons below show only while `UserInputService.PreferredInput` is `Touch`.
- Contexts replace sinking. `MenuContext` has a higher `Priority` than `PlayContext` and `Sink` on, and it is enabled only while the shop has `CloseShop` bound, so its B press never reaches anything below it.

## Solution

`src/client/Controls.luau`, the whole file:

```lua
--!strict

-- Every input the yard listens for is in this table: one action name,
-- the keyboard key, the gamepad button, whether a phone gets an
-- on-screen button, and the context the action belongs to. The Input
-- Action System turns each entry into instances: an InputAction inside
-- an InputContext, with one InputBinding per key and one for the touch
-- button. Remapping a control is an edit here, or, while playing, a new
-- KeyCode on one binding. Gamepad picks avoid the buttons Roblox already
-- uses: A jumps, X triggers a ProximityPrompt, and R2 is the tool button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

export type ActionName = "WrenchSwing" | "CameraFieldOfView" | "OpenSettings" | "CloseShop"

export type Handler = () -> ()

type ContextName = "PlayContext" | "MenuContext"

type Binding = {
	title: string,
	inputs: { Enum.KeyCode },
	touchButton: boolean,
	context: ContextName,
}

local BINDINGS: { [ActionName]: Binding } = {
	WrenchSwing = {
		title = "Swing",
		inputs = { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 },
		touchButton = true,
		context = "PlayContext",
	},
	CameraFieldOfView = {
		title = "Zoom",
		inputs = { Enum.KeyCode.Q, Enum.KeyCode.ButtonY },
		touchButton = true,
		context = "PlayContext",
	},
	OpenSettings = {
		title = "Settings",
		inputs = { Enum.KeyCode.P, Enum.KeyCode.DPadUp },
		touchButton = true,
		context = "PlayContext",
	},
	-- Bound only while the shop is open. A mouse or a finger uses the
	-- Close button instead, so no touch button.
	CloseShop = {
		title = "Close",
		inputs = { Enum.KeyCode.ButtonB },
		touchButton = false,
		context = "MenuContext",
	},
}

-- A menu sits above play. While the shop is open its context is on, and
-- Sink stops its keys from reaching anything with a lower priority.
local CONTEXTS: { [ContextName]: { priority: number, sink: boolean } } = {
	PlayContext = { priority = 1000, sink = false },
	MenuContext = { priority = 2000, sink = true },
}

local Controls = {}

local folder: Folder? = nil
local contexts: { [ContextName]: InputContext? } = {}
local actions: { [ActionName]: InputAction? } = {}
local presses: { [ActionName]: RBXScriptConnection? } = {}
local touchGui: ScreenGui? = nil
local touchCount = 0

local function inputsFolder(): Folder
	local existing = folder
	if existing ~= nil then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "Inputs"
	made.Parent = ReplicatedStorage
	folder = made
	return made
end

local function context(name: ContextName): InputContext
	local existing = contexts[name]
	if existing ~= nil then
		return existing
	end
	local made = Instance.new("InputContext")
	made.Name = name
	made.Priority = CONTEXTS[name].priority
	made.Sink = CONTEXTS[name].sink
	made.Enabled = false
	made.Parent = inputsFolder()
	contexts[name] = made
	return made
end

-- On-screen buttons show only while the player is using touch, and
-- follow them if they pick up a gamepad or a keyboard.
local function screen(): ScreenGui
	local existing = touchGui
	if existing ~= nil then
		return existing
	end
	local made = Instance.new("ScreenGui")
	made.Name = "TouchControls"
	made.ResetOnSpawn = false
	local function show()
		made.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	show()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	touchGui = made
	return made
end

local function touchButton(name: ActionName, title: string): TextButton
	touchCount += 1
	local button = Instance.new("TextButton")
	button.Name = name .. "Button"
	button.Text = title
	button.Size = UDim2.fromOffset(72, 72)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -24, 1, -(120 + touchCount * 84))
	button.TextSize = 18
	button.Parent = screen()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	return button
end

local function action(name: ActionName): InputAction
	local existing = actions[name]
	if existing ~= nil then
		return existing
	end
	local spec = BINDINGS[name]
	local made = Instance.new("InputAction")
	made.Name = name
	made.Type = Enum.InputActionType.Bool
	made.Enabled = false
	for _, key in spec.inputs do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = made
	end
	if spec.touchButton then
		local binding = Instance.new("InputBinding")
		binding.Name = "Touch"
		binding.UIButton = touchButton(name, spec.title)
		binding.Parent = made
	end
	made.Parent = context(spec.context)
	actions[name] = made
	return made
end

-- Every action exists from the first call on, bound or not, so a
-- remapping menu, a test or an InputActionLabel can find it. Touch
-- buttons stack in this order.
local ORDER: { ActionName } = {
	"WrenchSwing",
	"CameraFieldOfView",
	"OpenSettings",
	"CloseShop",
}
local built = false

local function build()
	if built then
		return
	end
	built = true
	for _, name: ActionName in ORDER do
		action(name)
	end
end

-- A context is on while at least one of its actions is bound.
local function refresh(name: ContextName)
	local on = false
	for _, actionName: ActionName in ORDER do
		local made = actions[actionName]
		if BINDINGS[actionName].context == name and made ~= nil and made.Enabled then
			on = true
		end
	end
	context(name).Enabled = on
end

function Controls.inputs(name: ActionName): { Enum.KeyCode }
	return table.clone(BINDINGS[name].inputs)
end

-- The InputAction behind a name, for a remapping menu or an
-- InputActionLabel that shows the right key for the current device.
function Controls.action(name: ActionName): InputAction
	build()
	return action(name)
end

-- Binds one action on keyboard, gamepad and touch at once. A second
-- bind with the same name replaces the first handler.
function Controls.bind(name: ActionName, handler: Handler)
	build()
	local made = action(name)
	local old = presses[name]
	if old ~= nil then
		old:Disconnect()
	end
	presses[name] = made.Pressed:Connect(handler)
	made.Enabled = true
	refresh(BINDINGS[name].context)
end

function Controls.unbind(name: ActionName)
	build()
	local old = presses[name]
	if old ~= nil then
		old:Disconnect()
		presses[name] = nil
	end
	local made = actions[name]
	if made ~= nil then
		made.Enabled = false
	end
	refresh(BINDINGS[name].context)
end

-- Pressed already fires once per press, so a press handler is the
-- callback itself. Kept so CombatClient, SettingsGui and ShopApp do not
-- change.
function Controls.onPress(callback: () -> ()): Handler
	return callback
end

return Controls
```

`src/client/CameraClient.luau`: the zoom handler no longer receives a state.

```lua
	-- Pressed fires once per press, so there is no state to check.
	local function onZoom()
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		narrow = not narrow
		tweenFieldOfView(camera, if narrow then NARROW_FOV else WIDE_FOV)
	end

	Controls.bind("CameraFieldOfView", onZoom)
```

`CombatClient`, `SettingsGui` and `ShopApp` stay as they are: `Controls.onPress(callback)` now returns the callback unchanged.

## The default client suite

`tests/client.luau` checks the three bound actions through `ContextActionService:GetAllBoundActionInfo()`, so after the move its binding checks fail. Replace the block from `local info = ...` to the end of `checkAction` with this, and drop the `ContextActionService` line at the top:

```lua
	local inputs = ReplicatedStorage:FindFirstChild("Inputs")
	local play = if inputs then inputs:FindFirstChild("PlayContext") else nil

	-- One action on all three devices: a key, a gamepad button, and an
	-- on-screen button for touch.
	local function checkAction(testName: string, actionName: string, key: Enum.KeyCode, button: Enum.KeyCode)
		local action = if play then play:FindFirstChild(actionName) else nil
		if action == nil or not action:IsA("InputAction") then
			fail(testName, actionName .. " is not an InputAction in Inputs.PlayContext")
			return
		end
		local hasTouch = false
		local hasKeyboard = false
		local hasGamepad = false
		for _, binding in action:GetChildren() do
			if binding:IsA("InputBinding") then
				if (binding.UIButton :: GuiButton?) ~= nil then
					hasTouch = true
				end
				if binding.KeyCode == key then
					hasKeyboard = true
				elseif binding.KeyCode == button then
					hasGamepad = true
				end
			end
		end
		if hasTouch and hasKeyboard and hasGamepad then
			pass(testName)
		else
			fail(
				testName,
				string.format(
					"touch=%s keyboard=%s gamepad=%s",
					tostring(hasTouch),
					tostring(hasKeyboard),
					tostring(hasGamepad)
				)
			)
		end
	end

```

With both changes, `scripts/typecheck.sh`, StyLua and Selene are clean at `m14-ship`.

## Check in Studio

- Device emulator on a phone: three round buttons (Swing, Zoom, Settings) on the right. Tapping Swing swings.
- Controller Emulator: R2 swings, Y zooms, D-pad up opens Settings. Open the shop and B closes it; with the shop closed, B does nothing of ours.
- With the wrench out, R2 should swing once. If it plays the swing twice, the tool's own activation is also firing; the server's per-player swing timer in `CombatService` still accepts only one hit.

Passes: `input_actions_context`, `input_actions_wrenchswing`, `input_actions_camerafieldofview`, `input_actions_opensettings`, `input_actions_closeshop`, `input_actions_menu_above_play`, `input_actions_no_cas`.
