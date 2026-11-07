--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the boot order chapter.
-- Run during Play, preferably on the server:
--   require(game.ReplicatedStorage.GameTests.challenges["boot-order"]).run()
-- WrenchBeforeMap must be true, and a Wrench tool must exist.
-- Not part of the default suite.

local Players = game:GetService("Players")
local StarterPack = game:GetService("StarterPack")

local NAME = "boot_wrench_before_map"

type Ctx = {
	player: Player?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function wrenchExists(): boolean
	local starter = StarterPack:FindFirstChild("Wrench")
	if starter ~= nil and starter:IsA("Tool") then
		return true
	end
	local player = Players:GetPlayers()[1]
	if player == nil then
		return false
	end
	local backpack = player:FindFirstChild("Backpack")
	local stored = backpack and backpack:FindFirstChild("Wrench")
	if stored ~= nil and stored:IsA("Tool") then
		return true
	end
	local character = player.Character
	local equipped = character and character:FindFirstChild("Wrench")
	return equipped ~= nil and equipped:IsA("Tool")
end

local function run(_ctx: Ctx?)
	if workspace:GetAttribute("WrenchBeforeMap") ~= true then
		fail(NAME, "WrenchBeforeMap is not true. Set it after CombatService.start and before MapBuilder.build")
		return
	end
	if not wrenchExists() then
		fail(NAME, "no Wrench in StarterPack, the backpack, or the character")
		return
	end
	pass(NAME)
end

return {
	name = "boot-order",
	milestone = "m06-drone-wrench",
	run = run,
}
