--!strict

-- Starts from m07-feel.
-- Level 2 for the input chapter: remap a control in one place.
-- Run on the client, the same way as tests/client.luau:
--   require(game.ReplicatedStorage.GameTests.challenges["input-remap"]).run(nil)
-- WrenchSwing must also answer ButtonR1, keep F, ButtonR2 and its touch
-- button, and CameraFieldOfView must be unchanged. Not part of the
-- default suite.

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local NAME = "input_remap"

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function has(bound: unknown, key: Enum.KeyCode): boolean
	if typeof(bound) ~= "table" then
		return false
	end
	local inputs = (bound :: { inputTypes: unknown }).inputTypes
	if typeof(inputs) ~= "table" then
		return false
	end
	return table.find(inputs :: { unknown }, key) ~= nil
end

local function run(_ctx: unknown)
	if RunService:IsServer() then
		fail(NAME, "run this module on the client, the same way as tests/client.luau")
		return
	end
	local info = ContextActionService:GetAllBoundActionInfo()
	local swing = info["WrenchSwing"]
	local zoom = info["CameraFieldOfView"]
	local touch = typeof(swing) == "table" and swing.createTouchButton == true
	local swingOk = has(swing, Enum.KeyCode.F)
		and has(swing, Enum.KeyCode.ButtonR2)
		and has(swing, Enum.KeyCode.ButtonR1)
	local zoomOk = has(zoom, Enum.KeyCode.Q)
		and has(zoom, Enum.KeyCode.ButtonY)
		and not has(zoom, Enum.KeyCode.ButtonR1)
	if touch and swingOk and zoomOk then
		pass(NAME)
	else
		fail(NAME, string.format("touch=%s swing=%s zoom=%s", tostring(touch), tostring(swingOk), tostring(zoomOk)))
	end
	print("TEST CLIENT DONE")
end

return {
	name = "input-remap",
	milestone = "m07-feel",
	run = run,
}
