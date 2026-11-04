--!strict

-- Client half of the playtest. Run it from the client command bar after
-- the server suite, in the same Play session:
--   require(game.ReplicatedStorage.GameTests.client)()
-- It reads what this player's screen actually shows.

local Players = game:GetService("Players")

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function run()
	local player = Players.LocalPlayer
	if player == nil then
		fail("client_suite", "LocalPlayer is nil")
		return
	end
	local playerGui = player:FindFirstChild("PlayerGui")
	if playerGui == nil then
		fail("hud_coins", "PlayerGui missing")
		return
	end

	local hud = playerGui:FindFirstChild("BeaconHud")
	local panel = hud and hud:FindFirstChild("Panel")
	local coins = panel and panel:FindFirstChild("Coins")
	local coinsText = if coins and coins:IsA("TextLabel") then coins.Text else ""
	if string.match(coinsText, "^Coins  %d+$") ~= nil then
		pass("hud_coins")
	else
		fail("hud_coins", "coins label was '" .. coinsText .. "'")
	end

	print("TEST CLIENT DONE")
end

return run
