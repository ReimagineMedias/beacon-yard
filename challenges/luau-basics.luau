--!strict

-- Starts from m06-drone-wrench.
-- Level 3 for the Luau basics chapter.
-- Run during Play, server or client:
--   require(game.ReplicatedStorage.GameTests.challenges["luau-basics"]).run()
-- Looks for Config.PAD_COUNT and for Pad1 through Pad6 under the yard.
-- Does not start a round. Not part of the default suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAME = "luau_basics_pad_count"

type Ctx = {
	player: Player?,
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run(_ctx: Ctx?)
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configModule = shared and shared:FindFirstChild("Config")
	if configModule == nil or not configModule:IsA("ModuleScript") then
		fail(NAME, "ReplicatedStorage.Shared.Config is missing")
		return
	end
	local config = require(configModule) :: { PAD_COUNT: number? }
	if config.PAD_COUNT ~= 6 then
		fail(NAME, "Config.PAD_COUNT is " .. tostring(config.PAD_COUNT) .. ", expected 6")
		return
	end

	local yard = workspace:FindFirstChild("Yard")
	local pads = yard and yard:FindFirstChild("CoinPads")
	if pads == nil then
		fail(NAME, "Workspace.Yard.CoinPads is missing")
		return
	end
	if pads:FindFirstChild("Pad0") ~= nil then
		fail(NAME, "Pad0 exists. Arrays start at 1")
		return
	end
	for index = 1, 6 do
		local pad = pads:FindFirstChild("Pad" .. tostring(index))
		if pad == nil or not pad:IsA("BasePart") then
			fail(NAME, "Pad" .. tostring(index) .. " is missing")
			return
		end
	end
	pass(NAME)
end

return {
	name = "luau-basics",
	milestone = "m06-drone-wrench",
	run = run,
}
