--!strict

-- Every input the yard listens for is in this table: one action name,
-- the keyboard key, the gamepad button, and whether a phone gets an
-- on-screen button. ContextActionService binds all three devices with one
-- call, so remapping a control is an edit here, not a hunt through the
-- client. Gamepad picks avoid the buttons Roblox already uses: A jumps,
-- X triggers a ProximityPrompt (the beacon and the shop), B cancels, and
-- R2 is the tool button the wrench takes.

local ContextActionService = game:GetService("ContextActionService")

export type ActionName = "WrenchSwing" | "CameraFieldOfView" | "OpenSettings" | "CloseShop" | "OpenProgress" | "OpenQuests"

export type Handler = (actionName: string, state: Enum.UserInputState, input: InputObject) -> Enum.ContextActionResult?

type Binding = {
	title: string,
	inputs: { Enum.KeyCode },
	touchButton: boolean,
}

local BINDINGS: { [ActionName]: Binding } = {
	WrenchSwing = {
		title = "Swing",
		inputs = { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 },
		touchButton = true,
	},
	CameraFieldOfView = {
		title = "Zoom",
		inputs = { Enum.KeyCode.Q, Enum.KeyCode.ButtonY },
		touchButton = true,
	},
	OpenSettings = {
		title = "Settings",
		inputs = { Enum.KeyCode.P, Enum.KeyCode.DPadUp },
		touchButton = true,
	},
	-- The progress panel (m16): upgrades, the rebuild and the season track.
	OpenProgress = {
		title = "Progress",
		inputs = { Enum.KeyCode.J, Enum.KeyCode.DPadRight },
		touchButton = true,
	},
	-- The quest board and the streak (QuestGui).
	OpenQuests = {
		title = "Quests",
		inputs = { Enum.KeyCode.K, Enum.KeyCode.DPadLeft },
		touchButton = true,
	},
	-- Bound only while the shop is open. A mouse or a finger uses the
	-- Close button instead, so no touch button.
	CloseShop = {
		title = "Close",
		inputs = { Enum.KeyCode.ButtonB },
		touchButton = false,
	},
}

local Controls = {}

function Controls.inputs(name: ActionName): { Enum.KeyCode }
	return table.clone(BINDINGS[name].inputs)
end

-- Binds one action on keyboard, gamepad and touch at once. A second
-- bind with the same name replaces the first, as BindAction does.
function Controls.bind(name: ActionName, handler: Handler)
	local binding = BINDINGS[name]
	ContextActionService:BindAction(name, handler, binding.touchButton, table.unpack(binding.inputs))
	if binding.touchButton then
		ContextActionService:SetTitle(name, binding.title)
	end
end

function Controls.unbind(name: ActionName)
	ContextActionService:UnbindAction(name)
end

-- Most handlers act once, when the press begins, and let everything
-- else (the release, a cancel) pass to the next binding.
function Controls.onPress(callback: () -> ()): Handler
	return function(_actionName: string, state: Enum.UserInputState, _input: InputObject)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		callback()
		return Enum.ContextActionResult.Sink
	end
end

return Controls
