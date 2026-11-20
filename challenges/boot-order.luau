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
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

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

local function run(ctx: Ctx?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	if workspace:GetAttribute("WrenchBeforeMap") ~= true then
		expect(NAME, false, "WrenchBeforeMap is not true. Set it after CombatService.start and before MapBuilder.build")
		return
	end
	if not wrenchExists() then
		expect(NAME, false, "no Wrench in StarterPack, the backpack, or the character")
		return
	end
	expect(NAME, true, "")
end

return {
	name = "boot-order",
	milestone = "m06-drone-wrench",
	run = run,
}
