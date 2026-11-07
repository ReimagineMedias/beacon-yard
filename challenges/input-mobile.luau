--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for a second action, YardHint.
-- Run this on the client, the same way as tests/client.luau.
-- Not part of the default suite.

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function hasInput(inputs: { Enum.KeyCode }, key: Enum.KeyCode): boolean
	for _, input in inputs do
		if input == key then
			return true
		end
	end
	return false
end

local function run(_ctx: { player: Player? }?)
	if RunService:IsServer() then
		fail("yard_hint", "run this module on the client, the same way as tests/client.luau")
		print("TEST CLIENT DONE")
		return
	end

	local info = ContextActionService:GetAllBoundActionInfo()
	local wrench = info["WrenchSwing"]
	local bound = info["YardHint"]
	if typeof(bound) ~= "table" then
		fail("yard_hint", "YardHint is not bound")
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
		pass("yard_hint")
	else
		fail(
			"yard_hint",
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
