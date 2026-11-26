--!strict

-- Starts from m14-ship.
-- Level 3 for the input chapter: move Controls.luau from
-- ContextActionService to the Input Action System. Run it on the client,
-- the same way as tests/client.luau, during Play:
--   require(game.ReplicatedStorage.GameTests.challenges["input-actions"]).run(nil)
-- It reads the instances under ReplicatedStorage.Inputs and checks that
-- ContextActionService no longer holds the yard's actions. Not part of
-- the default suite.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local ACTIONS = { "WrenchSwing", "CameraFieldOfView", "OpenSettings", "CloseShop" }

local function contextNamed(folder: Instance?, name: string): InputContext?
	local found = if folder then folder:FindFirstChild(name) else nil
	if found ~= nil and found:IsA("InputContext") then
		return found
	end
	return nil
end

-- What one action's bindings cover: its keys, and whether one binding
-- points at an on-screen button.
local function describe(context: InputContext?, name: string): (boolean, { [Enum.KeyCode]: boolean }, boolean)
	local found = if context then context:FindFirstChild(name) else nil
	if found == nil or not found:IsA("InputAction") then
		return false, {}, false
	end
	local keys: { [Enum.KeyCode]: boolean } = {}
	local touch = false
	for _, child in found:GetChildren() do
		if child:IsA("InputBinding") then
			keys[child.KeyCode] = true
			if (child.UIButton :: GuiButton?) ~= nil then
				touch = true
			end
		end
	end
	return found.Type == Enum.InputActionType.Bool, keys, touch
end

local function run(ctx: ChallengeCtx?)
	local function expect(name: string, ok: boolean, reason: string)
		if ctx ~= nil and ctx.expect ~= nil then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if RunService:IsServer() then
		expect("input_actions_context", false, "run this module on the client, the same way as tests/client.luau")
		print("TEST CLIENT DONE")
		return
	end

	local folder = ReplicatedStorage:FindFirstChild("Inputs")
	local play = contextNamed(folder, "PlayContext")
	local menu = contextNamed(folder, "MenuContext")
	expect(
		"input_actions_context",
		play ~= nil and menu ~= nil,
		"ReplicatedStorage.Inputs needs two InputContexts, PlayContext and MenuContext"
	)

	local function check(name: string, context: InputContext?, keys: { Enum.KeyCode }, wantTouch: boolean)
		local isBool, got, touch = describe(context, name)
		local missing = {}
		for _, key in keys do
			if not got[key] then
				table.insert(missing, key.Name)
			end
		end
		local ok = isBool and #missing == 0 and touch == wantTouch
		expect(
			"input_actions_" .. string.lower(name),
			ok,
			string.format(
				"%s: Bool=%s missing=[%s] touch button=%s (want %s)",
				name,
				tostring(isBool),
				table.concat(missing, ", "),
				tostring(touch),
				tostring(wantTouch)
			)
		)
	end

	check("WrenchSwing", play, { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 }, true)
	check("CameraFieldOfView", play, { Enum.KeyCode.Q, Enum.KeyCode.ButtonY }, true)
	check("OpenSettings", play, { Enum.KeyCode.P, Enum.KeyCode.DPadUp }, true)
	check("CloseShop", menu, { Enum.KeyCode.ButtonB }, false)

	local layered = play ~= nil and menu ~= nil and menu.Priority > play.Priority and menu.Sink
	expect(
		"input_actions_menu_above_play",
		layered,
		"MenuContext needs a higher Priority than PlayContext, and Sink on"
	)

	local info = ContextActionService:GetAllBoundActionInfo()
	local leftover = {}
	for _, name in ACTIONS do
		if info[name] ~= nil then
			table.insert(leftover, name)
		end
	end
	expect(
		"input_actions_no_cas",
		#leftover == 0,
		"still bound with ContextActionService: " .. table.concat(leftover, ", ")
	)

	print("TEST CLIENT DONE")
end

return {
	name = "input-actions",
	milestone = "m14-ship",
	run = run,
}
