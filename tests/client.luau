--!strict

-- Client half of the playtest. Run it from the client command bar after
-- the server suite, in the same Play session:
--   require(game.ReplicatedStorage.GameTests.client)()
-- It checks the HUD, its scale, the actions the player can actually
-- press on each device, and that Larger text grows the HUD.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

	if scaled("BeaconHud") and scaled("BeaconShop") and scaled("BeaconSettings") then
		pass("ui_scale")
	else
		fail("ui_scale", "BeaconHud, BeaconShop or BeaconSettings is missing ResponsiveScale")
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

	-- One action on all three devices: a key, a gamepad button, and an
	-- on-screen button for touch.
	local function checkAction(testName: string, actionName: string, key: Enum.KeyCode, button: Enum.KeyCode)
		local bound = info[actionName]
		if typeof(bound) ~= "table" then
			fail(testName, actionName .. " is not bound")
			return
		end
		local createTouch = bound.createTouchButton == true
		local inputs = bound.inputTypes
		local hasKeyboard = false
		local hasGamepad = false
		if typeof(inputs) == "table" then
			for _, input in inputs do
				if input == key then
					hasKeyboard = true
				elseif input == button then
					hasGamepad = true
				end
			end
		end
		if createTouch and hasKeyboard and hasGamepad then
			pass(testName)
		else
			fail(
				testName,
				string.format(
					"touch=%s keyboard=%s gamepad=%s",
					tostring(createTouch),
					tostring(hasKeyboard),
					tostring(hasGamepad)
				)
			)
		end
	end

	-- Instance streaming sends each client only the parts near it, which is
	-- what keeps a big world playable on a phone. The yard is about 100
	-- studs across, so the minimum radius must cover all of it.
	if workspace.StreamingEnabled and workspace.StreamingMinRadius >= 100 then
		pass("streaming_on")
	else
		fail(
			"streaming_on",
			string.format(
				"StreamingEnabled=%s StreamingMinRadius=%d",
				tostring(workspace.StreamingEnabled),
				workspace.StreamingMinRadius
			)
		)
	end

	-- The shop is a React tree. React names each Instance after its key,
	-- so the panel and every button must be there under their old names.
	local shop = playerGui:FindFirstChild("BeaconShop")
	local shopPanel = shop and shop:FindFirstChild("Panel")
	local missing: { string } = {}
	for _, childName in { "Title", "Wallet", "Speed", "Shield", "CoinPack", "SpeedPass", "Close" } do
		if shopPanel == nil or shopPanel:FindFirstChild(childName) == nil then
			table.insert(missing, childName)
		end
	end
	local packages = ReplicatedStorage:FindFirstChild("Packages")
	local hasReact = packages ~= nil
		and packages:FindFirstChild("React") ~= nil
		and packages:FindFirstChild("ReactRoblox") ~= nil
	if hasReact and shopPanel ~= nil and shopPanel:IsA("Frame") and #missing == 0 then
		pass("shop_react")
	else
		fail(
			"shop_react",
			string.format(
				"packages=%s panel=%s missing=%s",
				tostring(hasReact),
				tostring(shopPanel),
				table.concat(missing, ",")
			)
		)
	end

	-- The pass button names its id until one is set, then its state.
	local passButton = shopPanel and shopPanel:FindFirstChild("SpeedPass")
	local passText = if passButton and passButton:IsA("TextButton") then passButton.Text else ""
	if
		string.find(passText, "SPEED_PASS_ID", 1, true)
		or string.find(passText, "owned", 1, true)
		or string.find(passText, "Robux", 1, true)
	then
		pass("shop_speed_pass")
	else
		fail("shop_speed_pass", "SpeedPass button text was '" .. passText .. "'")
	end

	checkAction("swing_action", "WrenchSwing", Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
	checkAction("zoom_action", "CameraFieldOfView", Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
	checkAction("settings_action", "OpenSettings", Enum.KeyCode.P, Enum.KeyCode.DPadUp)

	-- Larger text goes through the server: ask, wait for the attribute
	-- to come back, then read the HUD. Put the option back afterwards.
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local setSetting = remotes and remotes:FindFirstChild("SetSetting")
	local coinsLabel = if coins and coins:IsA("TextLabel") then coins else nil
	if setSetting == nil or not setSetting:IsA("RemoteEvent") or coinsLabel == nil then
		fail("large_text", "SetSetting remote or the Coins label is missing")
	else
		local before = player:GetAttribute("LargeText") == true
		local function waitAttribute(value: boolean): boolean
			local deadline = os.clock() + 3
			while os.clock() < deadline do
				if (player:GetAttribute("LargeText") == true) == value then
					return true
				end
				task.wait(0.05)
			end
			return false
		end
		setSetting:FireServer("LargeText", true)
		local turnedOn = waitAttribute(true)
		task.wait(0.1)
		local largeSize = coinsLabel.TextSize
		task.wait(0.15)
		setSetting:FireServer("LargeText", false)
		local turnedOff = waitAttribute(false)
		task.wait(0.1)
		local normalSize = coinsLabel.TextSize
		if before then
			task.wait(0.15)
			setSetting:FireServer("LargeText", true)
		end
		if turnedOn and turnedOff and largeSize > normalSize and normalSize == 22 then
			pass("large_text")
		else
			fail(
				"large_text",
				string.format(
					"on=%s off=%s sizes %d -> %d",
					tostring(turnedOn),
					tostring(turnedOff),
					largeSize,
					normalSize
				)
			)
		end
	end
	-- RotorClient spins any tagged drone rig in the workspace. Build a
	-- tiny one on this client only, wait a few frames, and read the joint.
	local CollectionService = game:GetService("CollectionService")
	local rig = Instance.new("Model")
	rig.Name = "RotorSpinTest"
	local hub = Instance.new("Part")
	hub.Name = "Root"
	hub.Anchored = true
	hub.CanCollide = false
	hub.Transparency = 1
	hub.CFrame = CFrame.new(0, 300, 0)
	hub:SetAttribute("StunnedUntil", 0)
	hub.Parent = rig
	local blade = Instance.new("Part")
	blade.Name = "RotorTest"
	blade.Anchored = false
	blade.CanCollide = false
	blade.Massless = true
	blade.Transparency = 1
	blade.Size = Vector3.new(1, 0.1, 0.2)
	blade.CFrame = hub.CFrame
	blade.Parent = rig
	local motor = Instance.new("Motor6D")
	motor.Part0 = hub
	motor.Part1 = blade
	motor.Parent = hub
	CollectionService:AddTag(hub, "Drone")
	rig.Parent = workspace
	task.wait(0.3)
	local _, turned, _ = motor.Transform:ToEulerAnglesYXZ()
	rig:Destroy()
	if math.abs(turned) > 1e-3 then
		pass("rotor_spin")
	else
		fail("rotor_spin", "Motor6D.Transform did not turn")
	end

	-- The client store (m15) holds the server's PlayerState: the HUD's
	-- coins and round come from it, so they must agree with the server.
	local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
	local Store = require(client:WaitForChild("Store")) :: {
		ready: () -> boolean,
		get: (path: string) -> unknown,
	}
	local stats = player:FindFirstChild("leaderstats")
	local statCoins = stats and stats:FindFirstChild("Coins")
	local serverCoins = if statCoins and statCoins:IsA("IntValue") then statCoins.Value else -1
	local phase = workspace:GetAttribute("RoundPhase")
	local storePhase = Store.get("round.phase")
	local phaseMatches = storePhase == (if phase == "Active" or phase == "Cooldown" then phase else "Idle")
	if Store.ready() and Store.get("coins") == serverCoins and phaseMatches then
		pass("store_sync")
	else
		fail(
			"store_sync",
			string.format(
				"ready=%s store=%s server=%d phase=%s",
				tostring(Store.ready()),
				tostring(Store.get("coins")),
				serverCoins,
				tostring(storePhase)
			)
		)
	end

	-- The drone stream drops a packet older than the newest, across the
	-- 16-bit wrap.
	local DroneClient = require(client:WaitForChild("DroneClient")) :: {
		isNewer: (seq: number, last: number?) -> boolean,
	}
	if DroneClient.isNewer(3, 65534) and not DroneClient.isNewer(65534, 3) and not DroneClient.isNewer(7, 7) then
		pass("drone_stream_order")
	else
		fail("drone_stream_order", "isNewer does not handle the sequence wrap")
	end

	print("TEST CLIENT DONE")
end

return run
