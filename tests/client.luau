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
	checkAction("quests_action", "OpenQuests", Enum.KeyCode.K, Enum.KeyCode.DPadLeft)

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
		holding: () -> boolean,
	}
	if DroneClient.isNewer(3, 65534) and not DroneClient.isNewer(65534, 3) and not DroneClient.isNewer(7, 7) then
		pass("drone_stream_order")
	else
		fail("drone_stream_order", "isNewer does not handle the sequence wrap")
	end

	-- Hit feel (m16): a confirmed hit plays once; a repeat id and a miss
	-- play nothing.
	local CombatClient = require(client:WaitForChild("CombatClient")) :: {
		confirm: (
			hitId: unknown,
			position: unknown,
			damage: unknown,
			target: unknown
		) -> { playConfirm: boolean, hitStopSeconds: number }?,
		playSeen: (character: Model) -> boolean,
	}
	local first = CombatClient.confirm(900001, Vector3.new(0, 5, 0), 34, "Drone")
	local repeat_ = CombatClient.confirm(900001, Vector3.new(0, 5, 0), 34, "Drone")
	local malformed = CombatClient.confirm(900002, "nowhere", 34, "Drone")
	if first and first.playConfirm and repeat_ and not repeat_.playConfirm and malformed == nil then
		pass("hit_feel_once")
	else
		fail("hit_feel_once", "a hit must play once; a repeated id plays nothing and a malformed message is dropped")
	end

	-- Hit stop (m16): a confirmed hit on the drone holds its drawn position.
	-- Reduced motion has no hit stop, so there is nothing to hold then.
	local stopPlan = CombatClient.confirm(900003, Vector3.new(0, 5, 0), 34, "Drone")
	if stopPlan == nil or not stopPlan.playConfirm then
		fail("hit_stop_drone_hold", "a fresh drone hit did not play")
	elseif stopPlan.hitStopSeconds <= 0 then
		print("TEST SKIP hit_stop_drone_hold: Reduced motion has no hit stop")
	elseif DroneClient.holding() then
		pass("hit_stop_drone_hold")
	else
		fail("hit_stop_drone_hold", "DroneClient is not holding after a confirmed drone hit")
	end

	-- Another player's swing (m16): the relay handler plays the arc on that
	-- player's wrench. A stand-in character with a Wrench shows the Grip turn
	-- and then return to where it was.
	local seenCharacter = Instance.new("Model")
	seenCharacter.Name = "SwingSeenTest"
	local seenWrench = Instance.new("Tool")
	seenWrench.Name = "Wrench"
	local seenHandle = Instance.new("Part")
	seenHandle.Name = "Handle"
	seenHandle.Anchored = true
	seenHandle.CanCollide = false
	seenHandle.Transparency = 1
	seenHandle.Parent = seenWrench
	seenWrench.Grip = CFrame.new(0, 0, 0.5) * CFrame.Angles(0, math.rad(20), 0)
	seenWrench.Parent = seenCharacter
	seenCharacter.Parent = workspace
	local restGrip = seenWrench.Grip
	local function gripIsRest(): boolean
		local now = seenWrench.Grip
		return (now.Position - restGrip.Position).Magnitude < 1e-4
			and (now.LookVector - restGrip.LookVector).Magnitude < 1e-4
			and (now.UpVector - restGrip.UpVector).Magnitude < 1e-4
	end
	local seenStarted = CombatClient.playSeen(seenCharacter)
	local seenTurned = false
	local deadline = os.clock() + 0.25
	while os.clock() < deadline do
		task.wait()
		seenTurned = seenTurned or not gripIsRest()
	end
	task.wait(0.8)
	local restored = gripIsRest()
	seenCharacter:Destroy()
	if seenStarted and seenTurned and restored then
		pass("swing_seen_arc")
	else
		fail(
			"swing_seen_arc",
			string.format(
				"started=%s turned=%s restored=%s",
				tostring(seenStarted),
				tostring(seenTurned),
				tostring(restored)
			)
		)
	end

	-- The progress panel exists and no longer carries the quest board:
	-- QuestGui owns it, so the board is never shown twice.
	local progress = playerGui:FindFirstChild("BeaconProgress")
	local body = progress and progress:FindFirstChild("Body", true)
	if progress ~= nil and body ~= nil and body:FindFirstChild("QuestsTitle") == nil then
		pass("progress_panel")
	else
		fail("progress_panel", "BeaconProgress is missing or still lists the quest board")
	end

	-- The FTUE cues (FtueClient) read the OnboardingStep attribute. A player
	-- who finished onboarding (step 5) sees no hint and has no cue beam; a
	-- new player at step 1 to 4 has the cue layer built.
	local ftue = playerGui:FindFirstChild("BeaconFtue")
	local ftueStep = player:GetAttribute("OnboardingStep")
	local ftueHint = ftue and ftue:FindFirstChild("Hint")
	local character = player.Character
	local cueBeam = character ~= nil and character:FindFirstChild("FtueBeam", true) ~= nil
	if ftue == nil or ftueHint == nil or not ftueHint:IsA("TextLabel") then
		fail("ftue_client", "BeaconFtue or its Hint label is missing")
	elseif typeof(ftueStep) == "number" and ftueStep >= 5 and (ftueHint.Visible or cueBeam) then
		fail("ftue_client", "a player at step " .. tostring(ftueStep) .. " still sees a cue")
	else
		pass("ftue_client")
	end

	-- The quest board panel: a streak line with its grace status, and one
	-- row per quest the server replicated (three dailies and the weekly).
	local quests = playerGui:FindFirstChild("BeaconQuests")
	local questBody = quests and quests:FindFirstChild("Body", true)
	local streakLine = questBody and questBody:FindFirstChild("Streak")
	local rows = 0
	if questBody ~= nil then
		for _, child in questBody:GetChildren() do
			if string.sub(child.Name, 1, 6) == "Quest_" then
				rows += 1
			end
		end
	end
	if
		streakLine ~= nil
		and streakLine:IsA("TextLabel")
		and string.find(streakLine.Text, "Streak:", 1, true) ~= nil
		and rows == 4
	then
		pass("quest_gui")
	else
		fail("quest_gui", "BeaconQuests has no streak line, or rows = " .. tostring(rows) .. " (want 4)")
	end

	-- The offer banner (m16) is built and hidden until the server sends an
	-- offer after a drill: copy, Open shop and Close, and no Buy button.
	local offer = playerGui:FindFirstChild("BeaconOffer")
	local offerPanel = offer and offer:FindFirstChild("Panel")
	local offerButtons = offerPanel and offerPanel:FindFirstChild("Buttons")
	if
		offerPanel ~= nil
		and offerPanel:IsA("Frame")
		and not offerPanel.Visible
		and offerPanel:FindFirstChild("Copy") ~= nil
		and offerButtons ~= nil
		and offerButtons:FindFirstChild("OpenShop") ~= nil
		and offerButtons:FindFirstChild("Close") ~= nil
		and offerButtons:FindFirstChild("Buy") == nil
	then
		pass("offer_banner")
	else
		fail("offer_banner", "BeaconOffer needs a hidden Panel with Copy, OpenShop and Close")
	end

	-- The banner builds its own line (the server sends the kind and the
	-- Shield's coin price): the Shield line names coins and no Robux, and an
	-- unknown kind shows nothing.
	local OfferBanner = require(client:WaitForChild("OfferBanner")) :: {
		copyFor: (kind: unknown, price: unknown) -> string?,
	}
	local shieldLine = OfferBanner.copyFor("shield", 40)
	if
		shieldLine ~= nil
		and string.find(shieldLine, "40 coins", 1, true) ~= nil
		and string.find(shieldLine, "Robux", 1, true) == nil
		and OfferBanner.copyFor("mystery", 40) == nil
	then
		pass("offer_banner_copy")
	else
		fail("offer_banner_copy", "the Shield line should name 40 coins and no Robux; an unknown kind shows nothing")
	end

	-- The season banner (m17) says what a beat pays and how long is left.
	local SeasonBanner = require(client:WaitForChild("SeasonBanner")) :: {
		text: (
			season: { id: string, label: string, kind: string, endsAt: number, multiplier: number },
			now: number
		) -> string,
	}
	local bannerText = SeasonBanner.text(
		{ id = "rush-1", label = "Scrap Rush weekend", kind = "scrap_rush", endsAt = 1000 + 90000, multiplier = 2 },
		1000
	)
	local noBanner = SeasonBanner.text({ id = "", label = "", kind = "", endsAt = 0, multiplier = 1 }, 1000)
	if bannerText == "Scrap Rush weekend: pickups pay x2, 1d 1h left" and noBanner == "" then
		pass("season_banner")
	else
		fail("season_banner", "banner was '" .. bannerText .. "'")
	end

	print("TEST CLIENT DONE")
end

return run
