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
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
	player: Player?,
}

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

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configModule = shared and shared:FindFirstChild("Config")
	if configModule == nil or not configModule:IsA("ModuleScript") then
		expect(NAME, false, "ReplicatedStorage.Shared.Config is missing")
		return
	end
	local config = require(configModule) :: { PAD_COUNT: number? }
	if config.PAD_COUNT ~= 6 then
		expect(NAME, false, "Config.PAD_COUNT is " .. tostring(config.PAD_COUNT) .. ", expected 6")
		return
	end

	local yard = workspace:FindFirstChild("Yard")
	local pads = yard and yard:FindFirstChild("CoinPads")
	if pads == nil then
		expect(NAME, false, "Workspace.Yard.CoinPads is missing")
		return
	end
	if pads:FindFirstChild("Pad0") ~= nil then
		expect(NAME, false, "Pad0 exists. Arrays start at 1")
		return
	end
	for index = 1, 6 do
		local pad = pads:FindFirstChild("Pad" .. tostring(index))
		if pad == nil or not pad:IsA("BasePart") then
			expect(NAME, false, "Pad" .. tostring(index) .. " is missing")
			return
		end
	end
	expect(NAME, true, "")
end

return {
	name = "luau-basics",
	milestone = "m06-drone-wrench",
	run = run,
}
