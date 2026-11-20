--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a second action, YardHint.
-- Run this on the client, the same way as tests/client.luau.
-- Not part of the default suite.

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local function hasInput(inputs: { Enum.KeyCode }, key: Enum.KeyCode): boolean
	for _, input in inputs do
		if input == key then
			return true
		end
	end
	return false
end

local function run(ctx: { player: Player?, expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if RunService:IsServer() then
		expect("yard_hint", false, "run this module on the client, the same way as tests/client.luau")
		print("TEST CLIENT DONE")
		return
	end

	local info = ContextActionService:GetAllBoundActionInfo()
	local wrench = info["WrenchSwing"]
	local bound = info["YardHint"]
	if typeof(bound) ~= "table" then
		expect("yard_hint", false, "YardHint is not bound")
		print("TEST CLIENT DONE")
		return
	end

	local inputs = bound.inputTypes
	local list: { Enum.KeyCode } = if typeof(inputs) == "table" then inputs else {}
	local touch = bound.createTouchButton == true
	local keyboard = hasInput(list, Enum.KeyCode.G)
	local gamepad = hasInput(list, Enum.KeyCode.ButtonL2)
	local wrenchStill = typeof(wrench) == "table"
	if touch and keyboard and gamepad and wrenchStill then
		expect("yard_hint", true, "")
	else
		expect(
			"yard_hint",
			false,
			string.format(
				"touch=%s G=%s L2=%s wrench=%s",
				tostring(touch),
				tostring(keyboard),
				tostring(gamepad),
				tostring(wrenchStill)
			)
		)
	end

	print("TEST CLIENT DONE")
end

return {
	name = "input-mobile",
	milestone = "m06-drone-wrench",
	run = run,
}
