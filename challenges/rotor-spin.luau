--!strict

-- Starts from m13-art-pass.
-- Level 2 for the rigging chapter: a hurt drone's rotors race.
-- Run on the client, the same way as tests/client.luau:
--   require(game.ReplicatedStorage.GameTests.challenges["rotor-spin"]).run(nil)
-- RotorClient.speedFor takes a third argument, healthRatio (1 is full,
-- 0 is dead). At full health the speed is unchanged; at half health it is
-- 1.5 times faster; at no health twice as fast. Stunned and reduced
-- motion keep their own speeds. Not part of the default suite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAME = "rotor_spin_health"

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: unknown)
	if RunService:IsServer() then
		fail(NAME, "run this module on the client, the same way as tests/client.luau")
		return
	end
	local player = Players.LocalPlayer
	local scripts = player and player:FindFirstChild("PlayerScripts")
	local client = scripts and scripts:FindFirstChild("Client")
	local moduleScript = client and client:FindFirstChild("RotorClient")
	if moduleScript == nil or not moduleScript:IsA("ModuleScript") then
		fail(NAME, "PlayerScripts.Client.RotorClient is missing")
		return
	end
	-- speedFor is pure, so a second copy of the module is fine here.
	local RotorClient = require(moduleScript) :: {
		speedFor: (stunned: boolean, reducedMotion: boolean, healthRatio: number) -> number,
	}
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
		ROTOR_SPIN_SPEED: number,
		ROTOR_STUNNED_SPEED: number,
		ROTOR_REDUCED_SPEED: number,
	}

	local full = RotorClient.speedFor(false, false, 1)
	local half = RotorClient.speedFor(false, false, 0.5)
	local dead = RotorClient.speedFor(false, false, 0)
	local stunned = RotorClient.speedFor(true, false, 0.5)
	local reduced = RotorClient.speedFor(false, true, 0.5)
	local base = Config.ROTOR_SPIN_SPEED
	local ok = math.abs(full - base) < 1e-6
		and math.abs(half - base * 1.5) < 1e-6
		and math.abs(dead - base * 2) < 1e-6
		and stunned == Config.ROTOR_STUNNED_SPEED
		and reduced == Config.ROTOR_REDUCED_SPEED
	if ok then
		pass(NAME)
	else
		fail(
			NAME,
			string.format("full=%.2f half=%.2f dead=%.2f stunned=%.2f reduced=%.2f", full, half, dead, stunned, reduced)
		)
	end
	print("TEST CLIENT DONE")
end

return {
	name = "rotor-spin",
	milestone = "m13-art-pass",
	run = run,
}
