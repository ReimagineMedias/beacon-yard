--!strict

-- Client half of the playtest. Run it from the client command bar after
-- the server suite, in the same Play session:
--   require(game.ReplicatedStorage.GameTests.client)()
-- It checks the HUD, its scale, and the wrench action the player can
-- actually press.

local ContextActionService = game:GetService("ContextActionService")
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
		fail("ui_scale", "PlayerGui missing")
		return
	end

	local function scaled(name: string): boolean
		local gui = playerGui:FindFirstChild(name)
		if gui == nil or not gui:IsA("ScreenGui") then
			return false
		end
		local scale = gui:FindFirstChild("ResponsiveScale")
		return scale ~= nil and scale:IsA("UIScale") and scale.Scale >= 0.65 and scale.Scale <= 1.4
	end

	if scaled("BeaconHud") and scaled("BeaconShop") then
		pass("ui_scale")
	else
		fail("ui_scale", "BeaconHud or BeaconShop is missing ResponsiveScale")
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

	local objective = panel and panel:FindFirstChild("Objective")
	local objectiveText = if objective and objective:IsA("TextLabel") then objective.Text else ""
	local idleGoal = string.find(objectiveText, "hold E", 1, true) ~= nil
	local activeGoal = string.find(objectiveText, "wrench", 1, true) ~= nil
	local cooldownGoal = string.find(objectiveText, "Next drill in", 1, true) ~= nil
	if
		objectiveText ~= ""
		and (idleGoal or activeGoal or cooldownGoal)
		and string.find(objectiveText, "0.0s", 1, true) == nil
	then
		pass("hud_objective")
	else
		fail("hud_objective", "objective text was '" .. objectiveText .. "'")
	end

	local info = ContextActionService:GetAllBoundActionInfo()
	local bound = info["WrenchSwing"]
	if typeof(bound) ~= "table" then
		fail("swing_action", "WrenchSwing is not bound")
		return
	end
	local createTouch = bound.createTouchButton == true
	local inputs = bound.inputTypes
	local hasKeyboard = false
	local hasGamepad = false
	if typeof(inputs) == "table" then
		for _, input in inputs do
			if input == Enum.KeyCode.F then
				hasKeyboard = true
			elseif input == Enum.KeyCode.ButtonR2 then
				hasGamepad = true
			end
		end
	end
	if createTouch and hasKeyboard and hasGamepad then
		pass("swing_action")
	else
		fail(
			"swing_action",
			string.format(
				"touch=%s keyboard=%s gamepad=%s",
				tostring(createTouch),
				tostring(hasKeyboard),
				tostring(hasGamepad)
			)
		)
	end
	print("TEST CLIENT DONE")
end

return run
