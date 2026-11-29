--!strict

-- These tests run inside a real Play session. They move the live
-- character, call the server functions the remotes call, and read what
-- the game actually publishes. Nothing here is mocked. The server script
-- requires this module and exposes ServerScriptService.RunGameTests;
-- invoke that from the server command bar. Requiring it does nothing.
-- Test-only overrides, read when a round or coin respawn begins:
-- workspace.TestRoundSeconds, TestCooldownSeconds, TestCoinRespawnSeconds.
-- The game never sets them, and Config.luau itself stays at the real
-- numbers. A check that needs something this place does not have (a
-- published place, or an id in Ids.luau) prints TEST SKIP with the reason.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: {
	COIN_VALUE: number,
	COIN_RESPAWN_SECONDS: number,
	ROUND_SECONDS: number,
	COOLDOWN_SECONDS: number,
	DRONE_DAMAGE: number,
	WRENCH_DAMAGE: number,
	SURVIVAL_BONUS: number,
	SPEED_PRICE: number,
	SHIELD_PRICE: number,
	BOOST_SPEED: number,
	CRAWLER_MAX_HEALTH: number,
	CRAWLER_BOUNTY: number,
	PASS_SPEED_BONUS: number,
	EVENT_DEFAULT_MULTIPLIER: number,
	EVENT_MAX_MULTIPLIER: number,
	COIN_PACK_COINS: number,
	DATASTORE_NAME: string,
}
local Ids = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ids")) :: {
	COIN_PACK_PRODUCT_ID: number,
	SPEED_PASS_ID: number,
	BADGE_FIRST_DRILL: number,
	BADGE_DRONE_DOWN: number,
	WRENCH_SWING_ANIMATION: number,
	asset: (id: number) -> string?,
}

-- The server creates these in Remotes.init before any client asks.
local EXPECTED_REMOTES = {
	"RoundState",
	"Feedback",
	"ShopOpen",
	"ShopBuy",
	"Swing",
	"SetSetting",
	"State",
	"StateSync",
	"GrantCoins",
	"Upgrade",
	"ClaimQuest",
	"HitConfirm",
	"Offer",
	"SwingSeen",
}

type ProfileData = {
	coins: number,
	speedOwned: boolean,
	legacyImported: boolean,
	onboardingStep: number,
	recentPurchaseIds: { string },
}
type MockProfile = {
	Data: ProfileData,
	IsActive: (self: MockProfile) -> boolean,
	EndSession: (self: MockProfile) -> (),
	OnAfterSave: { Connect: (self: unknown, listener: () -> ()) -> RBXScriptConnection },
}
type MockStore = {
	StartSessionAsync: (self: MockStore, key: string) -> MockProfile?,
	GetAsync: (self: MockStore, key: string) -> MockProfile?,
	RemoveAsync: (self: MockStore, key: string) -> boolean,
}
type DataApi = {
	addCoins: (player: Player, amount: number) -> number,
	get: (player: Player) -> ProfileData,
	save: (player: Player) -> boolean,
	readSaved: (userId: number) -> ProfileData?,
	store: () -> DataStore?,
	profileStore: () -> { Mock: MockStore },
	setSpeedOwned: (player: Player, owned: boolean) -> (),
	applySpeed: (player: Player) -> (),
}
type MigrationApi = {
	template: () -> ProfileData,
	apply: (data: ProfileData, raw: unknown) -> boolean,
}
type ReceiptRulesApi = {
	RECENT_LIMIT: number,
	hasPurchase: (data: ProfileData, purchaseId: string) -> boolean,
	applyReceipt: (
		data: ProfileData,
		receipt: { PurchaseId: string, PlayerId: number, ProductId: number },
		grant: number
	) -> { evicted: string? }?,
	undoReceipt: (
		data: ProfileData,
		receipt: { PurchaseId: string, PlayerId: number, ProductId: number },
		grant: number,
		applied: { evicted: string? }
	) -> (),
}
type MonetizationApi = {
	process: (raw: unknown) -> Enum.ProductPurchaseDecision,
}
type ShopApi = {
	purchase: (player: Player, item: unknown) -> (),
}
type RoundApi = {
	requestStart: (player: Player) -> (),
}
type CombatApi = {
	trySwing: (player: Player, origin: unknown, direction: unknown) -> string,
	setRelayProbe: (probe: ((swinger: Player, recipients: { Player }) -> ())?) -> (),
}
type FlagApi = {
	multiplier: (enabled: unknown, value: unknown) -> number,
	available: () -> boolean,
	coinMultiplier: () -> number,
	refresh: () -> (),
	scrapRushWindow: () -> unknown,
	windowState: (rawWindow: unknown, now: number) -> string,
}
type RoleApi = {
	resolve: (placeId: number, lobbyId: number, yardId: number) -> string,
	current: () -> string,
	configured: () -> boolean,
}
type RulesApi = {
	readItem: (raw: unknown) -> { userId: number, at: number }?,
	plan: (items: { { userId: number, at: number } }, now: number, size: number, waitSeconds: number) -> { number }?,
	readMessage: (raw: unknown) -> { serverId: string, userIds: { number } }?,
	expectedPlayers: (teleportData: unknown) -> number,
	formatBoard: (rows: { { name: string, score: number } }, limit: number) -> string,
}
type LobbyApi = {
	build: () -> { folder: Folder, spawn: SpawnLocation, queuePrompt: ProximityPrompt, board: TextLabel },
}
type QueueApi = {
	join: (player: Player) -> string,
}
type BoardApi = {
	record: (player: Player, score: number) -> boolean,
	rows: () -> { { name: string, score: number } }?,
	useStore: (name: string?) -> (),
}
-- The server's drone table (DroneService.first), read-only here.
type LiveDrone = { position: Vector3, health: number, stunnedUntil: number }
type CrawlerFacts = { stunned: boolean, targetDistance: number?, pathFailed: boolean }
type BrainApi = {
	nextState: (state: string, facts: CrawlerFacts) -> string,
	shouldRepath: (now: number, lastPathAt: number, targetMoved: number, blockedAhead: boolean) -> boolean,
	agentParams: () -> { [string]: unknown },
}
type CrawlerApi = {
	spawnForTest: (position: Vector3, target: Vector3) -> Model,
}
type PassApi = {
	owns: (player: Player) -> boolean,
}
type BadgeApi = {
	award: (player: Player, key: "FIRST_DRILL" | "DRONE_DOWN") -> string,
}
type AnalyticsApi = {
	onboarding: (player: Player, step: "Joined" | "FirstCoin" | "FirstPurchase") -> boolean,
	onboardingIndex: (step: "Joined" | "FirstCoin" | "FirstPurchase") -> number,
}
type SettingsApi = {
	set: (player: Player, name: unknown, value: unknown) -> boolean,
}

local function serverModule(name: string): ModuleScript
	local server = ServerScriptService:WaitForChild("Server")
	local child = server:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " is not a ModuleScript")
	end
	return child
end

local DataService = require(serverModule("DataService")) :: DataApi
local DataMigration = require(serverModule("DataMigration")) :: MigrationApi
local MonetizationService = require(serverModule("MonetizationService")) :: MonetizationApi
local ReceiptRules = require(serverModule("ReceiptRules")) :: ReceiptRulesApi
local ShopService = require(serverModule("ShopService")) :: ShopApi
local RoundService = require(serverModule("RoundService")) :: RoundApi
local CombatService = require(serverModule("CombatService")) :: CombatApi
local SettingsService = require(serverModule("SettingsService")) :: SettingsApi
local CrawlerBrain = require(serverModule("CrawlerBrain")) :: BrainApi
local MatchRules = require(serverModule("MatchRules")) :: RulesApi
local FlagService = require(serverModule("FlagService")) :: FlagApi
local LobbyBuilder = require(serverModule("LobbyBuilder")) :: LobbyApi
local QueueService = require(serverModule("QueueService")) :: QueueApi
local LeaderboardService = require(serverModule("LeaderboardService")) :: BoardApi
local PlaceRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlaceRole")) :: RoleApi
local CrawlerService = require(serverModule("CrawlerService")) :: CrawlerApi
local DroneService = require(serverModule("DroneService")) :: { first: () -> LiveDrone? }
local DroneVisual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DroneVisual")) :: {
	build: (pivot: CFrame) -> { model: Model },
}
local PassService = require(serverModule("PassService")) :: PassApi
local BadgeAwards = require(serverModule("BadgeAwards")) :: BadgeApi
local Analytics = require(serverModule("Analytics")) :: AnalyticsApi

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function skip(name: string, reason: string)
	print("TEST SKIP " .. name .. ": " .. reason)
end

local function expect(name: string, ok: boolean, reason: string)
	if ok then
		pass(name)
	else
		fail(name, reason)
	end
end

local function waitFor(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

local function coinValue(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		return coins.Value
	end
	return -1
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	if character == nil then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function place(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function phase(): string
	local value = workspace:GetAttribute("RoundPhase")
	if typeof(value) == "string" then
		return value
	end
	return ""
end

-- The server's drone (m15): a table in DroneService with no part in
-- Workspace, so ask DroneService rather than look in Workspace.Yard.
local function liveDrone(): LiveDrone?
	return DroneService.first()
end

local function healthOf(root: BasePart): number
	local health = root:GetAttribute("Health")
	if typeof(health) == "number" then
		return health
	end
	return -1
end

local function equipWrench(player: Player): boolean
	local character = player.Character
	if character == nil then
		return false
	end
	local equipped = character:FindFirstChild("Wrench")
	if equipped and equipped:IsA("Tool") then
		return true
	end
	local backpack = player:FindFirstChild("Backpack")
	local stored = backpack and backpack:FindFirstChild("Wrench")
	local humanoid = humanoidOf(player)
	if stored and stored:IsA("Tool") and humanoid then
		humanoid:EquipTool(stored)
	end
	return waitFor(2, function()
		local tool = character:FindFirstChild("Wrench")
		return tool ~= nil and tool:IsA("Tool")
	end)
end

local function warningAllowed(message: string): boolean
	-- Each needle is justified in tests/README.md. Do not add one here
	-- without a row in that file.
	local allowed = {
		"[Ids]",
		"Config value not found for key",
		"DataStore unavailable",
		"DataStore session",
		"Asset type does not match",
	}
	for _, needle in allowed do
		if string.find(message, needle, 1, true) then
			return true
		end
	end
	return false
end

-- The Lobby place has no yard, so it has its own short suite.
local function runLobby(player: Player)
	local lobby = workspace:FindFirstChild("Lobby")
	local pad = lobby and lobby:FindFirstChild("QueuePad")
	local prompt = pad and pad:FindFirstChildOfClass("ProximityPrompt")
	local board = lobby and lobby:FindFirstChild("Board")
	local scores = board and board:FindFirstChild("Scores", true)
	expect(
		"lobby_built",
		lobby ~= nil
			and lobby:FindFirstChild("LobbySpawn") ~= nil
			and prompt ~= nil
			and scores ~= nil
			and scores:IsA("TextLabel")
			and scores.Text ~= "",
		"the lobby is missing its spawn, queue pad or board"
	)
	local profileReady = waitFor(10, function()
		return coinValue(player) >= 0
	end)
	expect("lobby_profile", profileReady, "leaderstats never arrived in the lobby")
	print("TEST SUITE DONE")
end

local function run()
	local player = Players:GetPlayers()[1]
	if player == nil then
		fail("suite", "no player in the server")
		return
	end
	local role = PlaceRole.current()
	if role == "Lobby" then
		runLobby(player)
		return
	elseif role == "Match" then
		skip("suite", "a match server starts its own round, so run the suite in Solo (the place ids at 0)")
		return
	end

	local characterReady = waitFor(10, function()
		return player.Character ~= nil and humanoidOf(player) ~= nil and coinValue(player) >= 0
	end)
	expect("player_ready", characterReady, "character or leaderstats never arrived")
	if not characterReady then
		return
	end

	expect(
		"config_numbers",
		Config.COIN_VALUE == 5
			and Config.COIN_RESPAWN_SECONDS == 4
			and Config.ROUND_SECONDS == 40
			and Config.COOLDOWN_SECONDS == 8
			and Config.DRONE_DAMAGE == 15
			and Config.WRENCH_DAMAGE == 34
			and Config.SURVIVAL_BONUS == 10,
		"Config.luau drifted from the contract"
	)

	local remoteFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local missingRemotes: { string } = {}
	for _, remoteName in EXPECTED_REMOTES do
		local remote = if remoteFolder then remoteFolder:FindFirstChild(remoteName) else nil
		if remote == nil or not remote:IsA("RemoteEvent") then
			table.insert(missingRemotes, remoteName)
		end
	end
	expect("remotes_ready", #missingRemotes == 0, "missing RemoteEvents: " .. table.concat(missingRemotes, ", "))

	-- Accessibility options are server-written player attributes. A bad
	-- name or a value that is not a boolean is refused.
	local hadDefaults = typeof(player:GetAttribute("ReducedMotion")) == "boolean"
		and typeof(player:GetAttribute("LargeText")) == "boolean"
	local previousLarge = player:GetAttribute("LargeText") == true
	local wrote = SettingsService.set(player, "LargeText", not previousLarge)
	local flipped = player:GetAttribute("LargeText") == not previousLarge
	local badName = SettingsService.set(player, "GodMode", true)
	local badValue = SettingsService.set(player, "LargeText", "yes")
	SettingsService.set(player, "LargeText", previousLarge)
	expect(
		"settings_attributes",
		hadDefaults and wrote and flipped and not badName and not badValue and player:GetAttribute("GodMode") == nil,
		string.format(
			"defaults=%s wrote=%s flipped=%s badName=%s badValue=%s",
			tostring(hadDefaults),
			tostring(wrote),
			tostring(flipped),
			tostring(badName),
			tostring(badValue)
		)
	)

	-- From m13 the walkway's variant is the CC0 metal plate. Without the
	-- generated variant it keeps plain Metal and no variant name.
	local yardFolder = workspace:FindFirstChild("Yard")
	local walkway = yardFolder and yardFolder:FindFirstChild("Walkway")
	local plateVariant = game:GetService("MaterialService"):FindFirstChild("beacon_yard_plate")
	if walkway == nil or not walkway:IsA("BasePart") then
		fail("walkway_variant", "Yard.Walkway is missing")
	else
		local wanted = if plateVariant ~= nil and plateVariant:IsA("MaterialVariant") then "beacon_yard_plate" else ""
		expect(
			"walkway_variant",
			walkway.Material == Enum.Material.Metal and walkway.MaterialVariant == wanted,
			string.format(
				"material %s variant '%s', wanted '%s'",
				walkway.Material.Name,
				walkway.MaterialVariant,
				wanted
			)
		)
	end

	local pads = workspace:FindFirstChild("Yard")
	local coinPads = pads and pads:FindFirstChild("CoinPads")
	local pad1 = coinPads and coinPads:FindFirstChild("Pad1")
	local pad2 = coinPads and coinPads:FindFirstChild("Pad2")
	if not (pad1 and pad1:IsA("BasePart") and pad2 and pad2:IsA("BasePart")) then
		fail("coin_pickup", "coin pads are missing")
		return
	end

	local beforePickup = coinValue(player)
	local coin1 = pad1:FindFirstChild("Coin")
	if coin1 == nil or not coin1:IsA("BasePart") then
		fail("coin_pickup", "Pad1 has no coin")
	else
		place(player, CFrame.new(coin1.Position + Vector3.new(0, 0, 5)))
		task.wait(0.15)
		place(player, CFrame.new(coin1.Position))
		local picked = waitFor(2, function()
			return coinValue(player) >= beforePickup + Config.COIN_VALUE
		end)
		expect(
			"coin_pickup",
			picked and coinValue(player) == beforePickup + Config.COIN_VALUE,
			string.format("coins %d -> %d, wanted +%d", beforePickup, coinValue(player), Config.COIN_VALUE)
		)
	end

	workspace:SetAttribute("TestCoinRespawnSeconds", 0.4)
	local coin2 = pad2:FindFirstChild("Coin")
	if coin2 == nil or not coin2:IsA("BasePart") then
		fail("coin_respawn", "Pad2 has no coin")
	else
		local beforeRespawn = coinValue(player)
		place(player, CFrame.new(coin2.Position + Vector3.new(0, 0, 5)))
		task.wait(0.15)
		place(player, CFrame.new(coin2.Position))
		local collected = waitFor(2, function()
			return pad2:FindFirstChild("Coin") == nil
		end)
		place(player, CFrame.new(-30, 6, 0))
		local respawned = waitFor(2, function()
			return pad2:FindFirstChild("Coin") ~= nil
		end)
		expect(
			"coin_respawn",
			collected and respawned and coinValue(player) == beforeRespawn + Config.COIN_VALUE,
			string.format(
				"collected=%s respawned=%s coins=%d",
				tostring(collected),
				tostring(respawned),
				coinValue(player)
			)
		)
	end
	workspace:SetAttribute("TestCoinRespawnSeconds", nil)

	DataService.addCoins(player, 80)
	DataService.setSpeedOwned(player, false)
	DataService.applySpeed(player)
	local beforeSpeed = coinValue(player)
	ShopService.purchase(player, "Speed")
	local humanoid = humanoidOf(player)
	-- The Speed Pass stacks on top of the coin upgrade.
	local passBonus = if PassService.owns(player) then Config.PASS_SPEED_BONUS else 0
	local speedOk = humanoid ~= nil and humanoid.WalkSpeed == Config.BOOST_SPEED + passBonus
	expect(
		"shop_speed",
		speedOk and coinValue(player) == beforeSpeed - Config.SPEED_PRICE,
		string.format(
			"coins %d -> %d, walk %s",
			beforeSpeed,
			coinValue(player),
			if humanoid then tostring(humanoid.WalkSpeed) else "nil"
		)
	)

	local beforeShield = coinValue(player)
	ShopService.purchase(player, "Shield")
	expect(
		"shop_shield",
		player:GetAttribute("ShieldCharges") == 1 and coinValue(player) == beforeShield - Config.SHIELD_PRICE,
		string.format(
			"coins %d -> %d, charges %s",
			beforeShield,
			coinValue(player),
			tostring(player:GetAttribute("ShieldCharges"))
		)
	)

	-- Spend the shield on the drone later. Damage is tested first, so clear it now.
	player:SetAttribute("ShieldCharges", 0)

	-- The crawler would bite the player mid-check and break the exact
	-- health numbers below, so it stays off for the round. The crawler
	-- checks further down spawn their own.
	workspace:SetAttribute("TestNoCrawler", true)
	workspace:SetAttribute("TestRoundSeconds", 14)
	workspace:SetAttribute("TestCooldownSeconds", 0.6)

	local problems: { string } = {}
	local watching = true
	local logConnection = LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		if not watching then
			return
		end
		if messageType == Enum.MessageType.MessageError then
			table.insert(problems, message)
		elseif messageType == Enum.MessageType.MessageWarning and not warningAllowed(message) then
			table.insert(problems, "warn: " .. message)
		end
	end)

	local seen: { { phase: string, at: number, ends: number } } = {}
	local watchPhase = task.spawn(function()
		local last = ""
		while watching do
			local nowPhase = phase()
			if nowPhase ~= "" and nowPhase ~= last then
				local endsAt = workspace:GetAttribute("RoundEndsAt")
				table.insert(seen, {
					phase = nowPhase,
					at = workspace:GetServerTimeNow(),
					ends = if typeof(endsAt) == "number" then endsAt else 0,
				})
				last = nowPhase
			end
			task.wait(0.05)
		end
	end)

	-- Each drill advances the wave once (RoundService.waveIndex, published as
	-- the DrillNumber attribute by DrillDirector).
	local waveBefore = workspace:GetAttribute("DrillNumber")
	local waveBeforeNumber = if typeof(waveBefore) == "number" then waveBefore else 0
	RoundService.requestStart(player)

	local becameActive = waitFor(3, function()
		return phase() == "Active" and liveDrone() ~= nil
	end)
	expect("round_active", becameActive, "phase stayed " .. phase())
	local waveNow = workspace:GetAttribute("DrillNumber")
	expect(
		"wave_advanced",
		waveNow == waveBeforeNumber + 1,
		string.format("DrillNumber was %d, now %s", waveBeforeNumber, tostring(waveNow))
	)

	-- The drone body clients draw (DroneVisual) is a rig: four rotors on
	-- Motor6D joints, free to turn. The server has no body, so build one
	-- here. The code-only stand-in and the uploaded model share this layout.
	local rigModel: Model? = DroneVisual.build(CFrame.new(0, 300, 0)).model
	local motors = 0
	local freeRotors = 0
	if rigModel ~= nil then
		for _, descendant in rigModel:GetDescendants() do
			if descendant:IsA("Motor6D") and descendant.Part1 ~= nil and descendant.Part0 ~= nil then
				if string.sub(descendant.Part1.Name, 1, 5) == "Rotor" then
					motors += 1
					if not descendant.Part1.Anchored then
						freeRotors += 1
					end
				end
			end
		end
	end
	if rigModel ~= nil then
		rigModel:Destroy()
	end
	expect(
		"drone_rig",
		motors == 4 and freeRotors == 4,
		string.format("rotor motors %d, unanchored rotors %d", motors, freeRotors)
	)

	local drone = liveDrone()
	local humanoidNow = humanoidOf(player)
	if drone and humanoidNow then
		local healthBefore = humanoidNow.Health
		place(player, CFrame.new(drone.position + Vector3.new(2, 0, 0)))
		local damaged = waitFor(1.5, function()
			local current = humanoidOf(player)
			return current ~= nil and current.Health <= healthBefore - Config.DRONE_DAMAGE + 0.1
		end)
		local afterTouch = humanoidOf(player)
		local dropped = if afterTouch then healthBefore - afterTouch.Health else 0
		expect(
			"drone_damage",
			damaged and math.abs(dropped - Config.DRONE_DAMAGE) < 0.2,
			string.format("health drop %.1f, wanted %d", dropped, Config.DRONE_DAMAGE)
		)
		place(player, CFrame.new(drone.position + Vector3.new(8, 1.5, 0)))
	else
		fail("drone_damage", "drone or humanoid missing")
	end

	local wrenchReady = equipWrench(player)
	local swingDrone = liveDrone()
	if not wrenchReady or swingDrone == nil then
		fail("wrench_kill", "wrench or drone missing")
	else
		local head = player.Character and player.Character:FindFirstChild("Head")
		if head == nil or not head:IsA("BasePart") then
			fail("wrench_kill", "no head")
		else
			local readings = { swingDrone.health }
			for _ = 1, 3 do
				local origin = head.Position
				local aim = swingDrone.position - origin
				CombatService.trySwing(player, origin, aim)
				task.wait(0.45)
				if swingDrone.health > 0 then
					table.insert(readings, swingDrone.health)
				else
					table.insert(readings, -1)
					break
				end
			end
			local killed = swingDrone.health <= 0 and liveDrone() ~= swingDrone
			expect(
				"wrench_kill",
				killed and readings[1] == 100 and readings[2] == 66 and readings[3] == 32,
				string.format("health %s killed=%s", table.concat(readings, ","), tostring(killed))
			)
		end
	end

	player:SetAttribute("ShieldCharges", 1)
	local respawnedDrone = waitFor(5, function()
		return liveDrone() ~= nil
	end)
	local shieldDrone = liveDrone()
	local shieldedHumanoid = humanoidOf(player)
	if not respawnedDrone or shieldDrone == nil or shieldedHumanoid == nil then
		fail("shield_absorb", "drone did not respawn")
	else
		local healthBefore = shieldedHumanoid.Health
		place(player, CFrame.new(shieldDrone.position + Vector3.new(2, 0, 0)))
		local absorbed = waitFor(1.5, function()
			return player:GetAttribute("ShieldCharges") == 0
		end)
		local afterAbsorb = humanoidOf(player)
		-- The default character Health script heals about 1 per second, so
		-- "no hit" means health did not drop by a drone strike.
		local held = afterAbsorb ~= nil and afterAbsorb.Health > healthBefore - 5
		expect(
			"shield_absorb",
			absorbed and held,
			string.format(
				"charges %s health %.1f -> %s",
				tostring(player:GetAttribute("ShieldCharges")),
				healthBefore,
				if afterAbsorb then string.format("%.1f", afterAbsorb.Health) else "nil"
			)
		)

		place(player, CFrame.new(-40, 8, -40))
		task.wait(1.15)
		local afterShield = humanoidOf(player)
		local liveDroneNow = liveDrone()
		if afterShield and liveDroneNow then
			local beforeSecond = afterShield.Health
			place(player, CFrame.new(liveDroneNow.position + Vector3.new(2, 0, 0)))
			local second = waitFor(1.5, function()
				local current = humanoidOf(player)
				return current ~= nil and current.Health <= beforeSecond - Config.DRONE_DAMAGE + 0.1
			end)
			expect("shield_then_damage", second, "second hit did not deal " .. tostring(Config.DRONE_DAMAGE))
		else
			fail("shield_then_damage", "player or drone missing after the absorb")
		end
		place(player, CFrame.new(-40, 8, -40))
	end

	local finished = waitFor(20, function()
		return phase() == "Idle" and #seen >= 3
	end)
	watching = false
	task.cancel(watchPhase)
	logConnection:Disconnect()

	local names = {}
	for _, entry in seen do
		table.insert(names, entry.phase)
	end
	local sequence = table.concat(names, ">")
	local activeEntry: { phase: string, at: number, ends: number }? = nil
	local cooldownEntry: { phase: string, at: number, ends: number }? = nil
	for _, entry in seen do
		if entry.phase == "Active" and activeEntry == nil then
			activeEntry = entry
		elseif entry.phase == "Cooldown" and cooldownEntry == nil then
			cooldownEntry = entry
		end
	end
	local activeSpan = if activeEntry then activeEntry.ends - activeEntry.at else -1
	local cooldownSpan = if cooldownEntry then cooldownEntry.ends - cooldownEntry.at else -1
	local timingsOk = activeSpan > 13 and activeSpan <= 14.05 and cooldownSpan > 0.2 and cooldownSpan <= 0.65
	expect(
		"round_sequence",
		finished
			and string.find(sequence, "Active", 1, true) ~= nil
			and string.find(sequence, "Cooldown", 1, true) ~= nil
			and string.find(sequence, "Idle", 1, true) ~= nil
			and timingsOk,
		string.format("sequence %s activeSpan %.2f cooldownSpan %.2f", sequence, activeSpan, cooldownSpan)
	)

	local coinsBeforeEnd = coinValue(player)
	-- Survival is paid as Cooldown begins. If the player lived, the bonus is already in the total.
	-- This assertion only checks the round returned to Idle with the player still in the server.
	expect(
		"round_idle",
		phase() == "Idle" and player.Parent ~= nil,
		"phase " .. phase() .. " coins " .. tostring(coinsBeforeEnd)
	)

	if #problems == 0 then
		pass("no_output_errors")
	else
		fail(
			"no_output_errors",
			table.concat(problems, " | ")
				.. ' (warnings that say "Config value not found for key", an undefined Experience Config key, are ignored)'
		)
	end

	workspace:SetAttribute("TestRoundSeconds", nil)
	workspace:SetAttribute("TestCooldownSeconds", nil)
	workspace:SetAttribute("TestCoinRespawnSeconds", nil)
	workspace:SetAttribute("TestNoCrawler", nil)

	-- Two places. The role comes from the place id, so every case is a
	-- plain function call.
	expect(
		"place_role",
		PlaceRole.resolve(11, 11, 22) == "Lobby"
			and PlaceRole.resolve(22, 11, 22) == "Match"
			and PlaceRole.resolve(33, 11, 22) == "Solo"
			and PlaceRole.resolve(11, 0, 22) == "Solo"
			and PlaceRole.resolve(22, 11, 0) == "Solo"
			and PlaceRole.resolve(0, 0, 0) == "Solo",
		"PlaceRole.resolve gave a wrong role"
	)

	-- Matchmaking rules, and the checks on everything that comes from
	-- outside the server.
	local full = { { userId = 1, at = 100 }, { userId = 2, at = 101 }, { userId = 3, at = 102 } }
	local group = MatchRules.plan(full, 101, 2, 20)
	local lonely = MatchRules.plan({ { userId = 1, at = 100 } }, 105, 2, 20)
	local patient = MatchRules.plan({ { userId = 1, at = 100 } }, 125, 2, 20)
	local twice = MatchRules.plan({ { userId = 1, at = 100 }, { userId = 1, at = 101 } }, 101, 2, 20)
	local message = MatchRules.readMessage({ serverId = "abc", userIds = { 5, 6 } })
	local board = { { name = "Ana", score = 90 }, { name = "Bo", score = 40 } }
	-- A message that mixes numbers and text, as one from outside could.
	local mixedIds: { unknown } = { 1, "x" }
	expect(
		"match_rules",
		group ~= nil
			and #group == 2
			and group[1] == 1
			and lonely == nil
			and patient ~= nil
			and #patient == 1
			and twice == nil
			and MatchRules.readItem({ userId = 7, at = 5 }) ~= nil
			and MatchRules.readItem({ userId = "7", at = 5 }) == nil
			and MatchRules.readItem({ userId = -1, at = 5 }) == nil
			and MatchRules.readItem("nope") == nil
			and message ~= nil
			and #message.userIds == 2
			and MatchRules.readMessage({ serverId = "", userIds = { 1 } }) == nil
			and MatchRules.readMessage({ serverId = "abc", userIds = mixedIds }) == nil
			and MatchRules.readMessage({ serverId = "abc", userIds = {} }) == nil
			and MatchRules.expectedPlayers({ expected = 3 }) == 3
			and MatchRules.expectedPlayers({ expected = 500 }) == 50
			and MatchRules.expectedPlayers(nil) == 1
			and MatchRules.formatBoard({}, 10) == "No scores yet"
			and MatchRules.formatBoard(board, 1) == "1. Ana  90",
		"a MatchRules answer was wrong"
	)

	-- The lobby builds without a place of its own, so build it, read it,
	-- and remove it again.
	local lobbyHandles = LobbyBuilder.build()
	local lobbyOk = lobbyHandles.spawn:IsA("SpawnLocation")
		and lobbyHandles.queuePrompt.Parent ~= nil
		and lobbyHandles.board.Text ~= ""
		and workspace:FindFirstChild("Lobby") == lobbyHandles.folder
	lobbyHandles.folder:Destroy()
	expect("lobby_build", lobbyOk, "LobbyBuilder.build did not return a complete lobby")

	-- Without both place ids the queue refuses instead of touching a
	-- MemoryStore. With them set, joining would queue you for real.
	if PlaceRole.configured() then
		skip("queue_off", "PLACE_ID and YARD_PLACE_ID are set, and joining would use the real queue")
	else
		expect("queue_off", QueueService.join(player) == "off", "the queue did not refuse with the place ids at 0")
	end

	-- The leaderboard keeps the best score. It runs against a throwaway
	-- store, never the real one, and skips where DataStores are closed.
	local testStore = "BeaconYard_Test_" .. string.gsub(game:GetService("HttpService"):GenerateGUID(false), "-", "")
	LeaderboardService.useStore(testStore)
	local boardRows = LeaderboardService.rows()
	if boardRows == nil then
		skip("leaderboard_best", "DataStores are unavailable in this place")
	else
		local first = LeaderboardService.record(player, 42)
		local second = LeaderboardService.record(player, 7)
		-- GetSortedAsync is cached for a few seconds, and the probe above cached
		-- an empty page, so wait for the new row instead of reading it at once.
		local after = LeaderboardService.rows()
		local deadline = os.clock() + 15
		while after ~= nil and #after == 0 and os.clock() < deadline do
			task.wait(1)
			after = LeaderboardService.rows()
		end
		local top = if after then after[1] else nil
		expect(
			"leaderboard_best",
			first and second and after ~= nil and #after == 1 and top ~= nil and top.score == 42,
			string.format(
				"first=%s second=%s rows=%d top=%s",
				tostring(first),
				tostring(second),
				if after then #after else -1,
				if top then tostring(top.score) else "nil"
			)
		)
		pcall(function()
			game:GetService("DataStoreService"):GetOrderedDataStore(testStore):RemoveAsync(tostring(player.UserId))
		end)
	end
	LeaderboardService.useStore(nil)

	-- The shop's words are plain functions, so every sentence is checked
	-- here with no UI at all.
	local ShopLabels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShopLabels")) :: {
		item: (name: string, price: number, coins: number, detail: string) -> string,
		wallet: (coins: number) -> string,
		pack: (ready: boolean, packCoins: number, t: unknown?, robux: number?) -> string,
		pass: (ready: boolean, owned: boolean, bonus: number) -> string,
		source: () -> { [string]: string },
	}
	expect(
		"shop_labels",
		ShopLabels.item("Speed", 25, 10, "faster for good") == "Speed\n25 coins, need 15 more"
			and ShopLabels.item("Speed", 25, 25, "faster for good") == "Speed\n25 coins, faster for good"
			and ShopLabels.wallet(7) == "You have 7 coins"
			and string.find(ShopLabels.pack(false, 50), "COIN_PACK_PRODUCT_ID", 1, true) ~= nil
			and ShopLabels.pack(true, 50) == "Coin Pack\n50 coins, Robux"
			and ShopLabels.pack(true, 50, nil, 99) == "Coin Pack\n50 coins, 99 Robux"
			and string.find(ShopLabels.pass(false, false, 4), "SPEED_PASS_ID", 1, true) ~= nil
			and ShopLabels.pass(true, true, 4) == "Speed Pass\nowned"
			and string.find(ShopLabels.pass(true, false, 4), "+4 speed", 1, true) ~= nil,
		"a ShopLabels sentence changed"
	)

	-- The CSV is the other half of ShopLabels: the same keys, the same
	-- English, and a French and a Spanish column that a Translator reads.
	local strings = game:GetService("LocalizationService"):FindFirstChild("BeaconStrings")
	if strings == nil or not strings:IsA("LocalizationTable") then
		fail("localization_table", "LocalizationService.BeaconStrings is missing")
	else
		local source = ShopLabels.source()
		local entries = strings:GetEntries() :: { { Key: string, Source: string } }
		local sourceCount = 0
		for _ in source do
			sourceCount += 1
		end
		local drift: { string } = {}
		for _, entry in entries do
			if source[entry.Key] ~= entry.Source then
				table.insert(drift, entry.Key)
			end
		end
		local french = strings:GetTranslator("fr")
		local spanish = strings:GetTranslator("es")
		local frenchClose = french:FormatByKey("shop.close")
		local frenchPrice = french:FormatByKey("shop.price", { n = "5" })
		local spanishWallet = spanish:FormatByKey("shop.wallet", { n = "7" })
		expect(
			"localization_table",
			#entries == sourceCount
				and #drift == 0
				and frenchClose == "Fermer"
				and frenchPrice == "5 pièces"
				and spanishWallet == "Tienes 7 monedas",
			string.format(
				"entries=%d keys=%d drift=%s fr=%s,%s es=%s",
				#entries,
				sourceCount,
				table.concat(drift, ","),
				frenchClose,
				frenchPrice,
				spanishWallet
			)
		)
	end

	-- The event flag. The rules are pure. The live check turns the flag on
	-- with a testing value, which only this server sees, and skips where
	-- Experience Configs did not load.
	expect(
		"event_flag_rules",
		FlagService.multiplier(nil, nil) == 1
			and FlagService.multiplier(false, 3) == 1
			and FlagService.multiplier("yes", 3) == 1
			and FlagService.multiplier(true, 3) == 3
			and FlagService.multiplier(true, "x") == Config.EVENT_DEFAULT_MULTIPLIER
			and FlagService.multiplier(true, 99) == Config.EVENT_MAX_MULTIPLIER
			and FlagService.multiplier(true, 0.2) == 1,
		"a FlagService rule gave the wrong multiplier"
	)
	if not FlagService.available() then
		skip("event_flag_live", "Experience Configs did not load in this place")
	else
		local ConfigService = game:GetService("ConfigService")
		-- windowedMultiplier also reads the published scrap_rush_window, so
		-- look at the window first. Only unset or active lets the testing
		-- values pay out. This test cannot set the window: the docs show
		-- SetTestingValue with plain values only.
		local rawWindow = FlagService.scrapRushWindow()
		local windowState = FlagService.windowState(rawWindow, os.time())
		local before = FlagService.coinMultiplier()
		ConfigService:SetTestingValue("scrap_rush", true)
		ConfigService:SetTestingValue("scrap_rush_multiplier", 3)
		FlagService.refresh()
		local during = FlagService.coinMultiplier()
		ConfigService:ClearTestingValue("scrap_rush")
		ConfigService:ClearTestingValue("scrap_rush_multiplier")
		FlagService.refresh()
		local after = FlagService.coinMultiplier()
		local detail = string.format("before=%g during=%g after=%g", before, during, after)
		if windowState == "unset" or windowState == "active" then
			expect("event_flag_live", before == after and during == 3, detail)
		else
			local encoded, window = pcall(function()
				return game:GetService("HttpService"):JSONEncode(rawWindow)
			end)
			if not encoded then
				window = tostring(rawWindow)
			end
			expect(
				"event_flag_live",
				before == after and during == 1,
				string.format(
					"with scrap_rush_window %s (%s) the multiplier should stay 1: %s",
					windowState,
					window,
					detail
				)
			)
			print(
				string.format(
					"TEST NOTE event_flag_live: scrap_rush_window is %s (%s); the multiplier stays 1 outside it, so the test expects 1, not 3",
					windowState,
					window
				)
			)
		end
	end

	-- The crawler's decisions, with no crawler needed.
	local function brain(state: string, stunned: boolean, distance: number?, failed: boolean): string
		return CrawlerBrain.nextState(state, { stunned = stunned, targetDistance = distance, pathFailed = failed })
	end
	local params = CrawlerBrain.agentParams()
	expect(
		"crawler_brain",
		brain("Idle", false, nil, false) == "Idle"
			and brain("Idle", false, 20, false) == "Chase"
			and brain("Idle", false, 60, false) == "Idle"
			and brain("Chase", false, 3, false) == "Attack"
			and brain("Attack", true, 2, false) == "Stunned"
			and brain("Stunned", false, 20, false) == "Idle"
			and brain("Chase", false, 20, true) == "Idle"
			and CrawlerBrain.shouldRepath(1.0, 0.9, 0, true)
			and not CrawlerBrain.shouldRepath(1.0, 0.9, 10, false)
			and CrawlerBrain.shouldRepath(2.0, 1.0, 6, false)
			and not CrawlerBrain.shouldRepath(5.0, 1.0, 2, false)
			and typeof(params.AgentRadius) == "number"
			and typeof(params.AgentHeight) == "number",
		"a CrawlerBrain rule drifted from the state table"
	)

	-- A real crawler, a real wall and a real path. The wall sits in the
	-- empty north-west corner, between the crawler and its target, so the
	-- straight line is blocked and the only way there is around the end.
	local testWall = Instance.new("Part")
	testWall.Name = "CrawlerTestWall"
	testWall.Anchored = true
	testWall.Size = Vector3.new(20, 8, 2)
	testWall.Position = Vector3.new(-34, 4, 28)
	testWall.Parent = workspace
	task.wait(1) -- the navigation mesh needs a moment to see a new wall
	local crawlerStart = Vector3.new(-36, 2.5, 38)
	local crawlerGoal = Vector3.new(-36, 2.5, 18)
	local sightParams = RaycastParams.new()
	sightParams.FilterType = Enum.RaycastFilterType.Include
	sightParams.FilterDescendantsInstances = { testWall }
	local blockedLine = workspace:Raycast(crawlerStart, crawlerGoal - crawlerStart, sightParams) ~= nil
	local walker = CrawlerService.spawnForTest(crawlerStart, crawlerGoal)
	local walkerRoot = walker.PrimaryPart
	local sawChase = false
	local arrived = false
	if walkerRoot ~= nil then
		arrived = waitFor(25, function()
			if walkerRoot.Parent == nil then
				return false
			end
			if walkerRoot:GetAttribute("State") == "Chase" then
				sawChase = true
			end
			local offset = walkerRoot.Position - crawlerGoal
			return Vector3.new(offset.X, 0, offset.Z).Magnitude <= 5
		end)
	end
	local walkerEnd = if walkerRoot then walkerRoot.Position else Vector3.zero
	walker:Destroy()
	testWall:Destroy()
	expect(
		"crawler_path",
		blockedLine and sawChase and arrived,
		string.format(
			"blockedLine=%s sawChase=%s arrived=%s ended at (%.1f, %.1f, %.1f)",
			tostring(blockedLine),
			tostring(sawChase),
			tostring(arrived),
			walkerEnd.X,
			walkerEnd.Y,
			walkerEnd.Z
		)
	)

	-- The wrench reaches a crawler through its tag. Two hits (34 each)
	-- take its 68 health, and the second pays the bounty.
	local south = Vector3.new(30, 2.5, -40)
	place(player, CFrame.new(30, 3, -30))
	task.wait(0.3)
	local victim = CrawlerService.spawnForTest(south, south)
	local victimRoot = victim.PrimaryPart
	local armed = equipWrench(player)
	local victimHead = player.Character and player.Character:FindFirstChild("Head")
	if victimRoot == nil or not armed or victimHead == nil or not victimHead:IsA("BasePart") then
		victim:Destroy()
		fail("crawler_wrench", "crawler, wrench or head missing")
	else
		task.wait(0.6)
		local coinsBefore = coinValue(player)
		local aim = victimRoot.Position - victimHead.Position
		local first = CombatService.trySwing(player, victimHead.Position, aim)
		local afterFirst = healthOf(victimRoot)
		task.wait(0.5)
		local second = CombatService.trySwing(player, victimHead.Position, victimRoot.Position - victimHead.Position)
		task.wait(0.2)
		local gone = victimRoot.Parent == nil
		victim:Destroy()
		expect(
			"crawler_wrench",
			first == "hit"
				and second == "hit"
				and afterFirst == Config.CRAWLER_MAX_HEALTH - Config.WRENCH_DAMAGE
				and gone
				and coinValue(player) == coinsBefore + Config.CRAWLER_BOUNTY,
			string.format(
				"first=%s second=%s health after first %d gone=%s coins %d -> %d",
				first,
				second,
				afterFirst,
				tostring(gone),
				coinsBefore,
				coinValue(player)
			)
		)
	end
	place(player, CFrame.new(-40, 8, -40))

	-- The procedural swing is relayed (m16): a swing the server accepted
	-- reaches every other client, never the swinger, and a rejected swing
	-- reaches nobody. With a real swing animation there is no relay (the
	-- animation replicates), so the check skips. The probe sees the list
	-- CombatService fired to.
	if Ids.asset(Ids.WRENCH_SWING_ANIMATION) ~= nil then
		skip("swing_relay", "a real swing animation replicates, so nothing is relayed")
	else
		local relayHead = player.Character and player.Character:FindFirstChild("Head")
		if not equipWrench(player) or relayHead == nil or not relayHead:IsA("BasePart") then
			fail("swing_relay", "wrench or head missing")
		else
			task.wait(0.6)
			local relays: { { swinger: Player, recipients: { Player } } } = {}
			CombatService.setRelayProbe(function(swinger: Player, recipients: { Player })
				table.insert(relays, { swinger = swinger, recipients = recipients })
			end)
			local accepted = CombatService.trySwing(player, relayHead.Position, Vector3.new(0, 1, 0))
			local rejected = CombatService.trySwing(player, relayHead.Position, Vector3.zero)
			CombatService.setRelayProbe(nil)
			local first = relays[1]
			local toSwinger = false
			if first ~= nil then
				for _, recipient in first.recipients do
					toSwinger = toSwinger or recipient == player
				end
			end
			expect(
				"swing_relay",
				accepted ~= "rejected"
					and rejected == "rejected"
					and #relays == 1
					and first ~= nil
					and first.swinger == player
					and not toSwinger
					and #first.recipients == #Players:GetPlayers() - 1,
				string.format(
					"accepted=%s rejected=%s relays=%d recipients=%d players=%d toSwinger=%s",
					accepted,
					rejected,
					#relays,
					if first ~= nil then #first.recipients else -1,
					#Players:GetPlayers(),
					tostring(toSwinger)
				)
			)
		end
	end

	local HttpService = game:GetService("HttpService")

	-- The m09 record shape becomes a ProfileStore profile. DataMigration is
	-- pure, so this runs in any place.
	local fresh = DataMigration.template()
	local imported = DataMigration.apply(fresh, { coins = 120.7, speedOwned = true, sessionJob = "old", sessionAt = 1 })
	local again = DataMigration.apply(fresh, { coins = 999, speedOwned = false })
	local earned = DataMigration.template()
	earned.coins = 15
	DataMigration.apply(earned, { coins = 30, speedOwned = false })
	local junk = DataMigration.template()
	local junkImported = DataMigration.apply(junk, { coins = -5, speedOwned = "yes" })
	local none = DataMigration.template()
	local noneImported = DataMigration.apply(none, nil)
	expect(
		"legacy_migrate",
		imported
			and fresh.coins == 120
			and fresh.speedOwned
			and fresh.legacyImported
			and not again
			and earned.coins == 45
			and junkImported
			and junk.coins == 0
			and not junk.speedOwned
			and not noneImported
			and none.legacyImported,
		string.format(
			"fresh=%s earned=%d junk=%s none=%s again=%s",
			HttpService:JSONEncode(fresh),
			earned.coins,
			HttpService:JSONEncode(junk),
			HttpService:JSONEncode(none),
			tostring(again)
		)
	)

	-- The receipt rules are pure too: the id lands with the coins, a repeat
	-- grants nothing, the list stays bounded, and a failed save is undone.
	local ledger = DataMigration.template()
	local ledgerReceipt = { PurchaseId = "p-1", PlayerId = 1, ProductId = 1 }
	local ledgerFirst = ReceiptRules.applyReceipt(ledger, ledgerReceipt, 50)
	local ledgerRepeat = ReceiptRules.applyReceipt(ledger, ledgerReceipt, 50)
	local ledgerCoins = ledger.coins
	if ledgerFirst ~= nil then
		ReceiptRules.undoReceipt(ledger, ledgerReceipt, 50, ledgerFirst)
	end
	local ledgerUndone = ledger.coins == 0 and not ReceiptRules.hasPurchase(ledger, "p-1")
	local crowded = DataMigration.template()
	for index = 1, ReceiptRules.RECENT_LIMIT + 5 do
		ReceiptRules.applyReceipt(crowded, { PurchaseId = "c-" .. index, PlayerId = 1, ProductId = 1 }, 1)
	end
	expect(
		"receipt_rules",
		ledgerFirst ~= nil
			and ledgerRepeat == nil
			and ledgerCoins == 50
			and ledgerUndone
			and #crowded.recentPurchaseIds == ReceiptRules.RECENT_LIMIT
			and not ReceiptRules.hasPurchase(crowded, "c-5")
			and ReceiptRules.hasPurchase(crowded, "c-6")
			and DataMigration.template().recentPurchaseIds ~= DataMigration.template().recentPurchaseIds,
		string.format(
			"first=%s repeat=%s coins=%d undone=%s kept=%d",
			tostring(ledgerFirst ~= nil),
			tostring(ledgerRepeat ~= nil),
			ledgerCoins,
			tostring(ledgerUndone),
			#crowded.recentPurchaseIds
		)
	)

	-- ProfileStore's Mock is the same store kept in server memory, so
	-- load, lock and save are testable without DataStore access.
	local mock = DataService.profileStore().Mock
	local mockKey = "Test_" .. string.gsub(HttpService:GenerateGUID(false), "-", "")
	local session = mock:StartSessionAsync(mockKey)
	if session == nil then
		fail("profile_load", "Mock:StartSessionAsync returned nil")
		skip("profile_session_lock", "no mock session")
		skip("profile_save", "no mock session")
	else
		local data = session.Data
		expect(
			"profile_load",
			data.coins == 0 and data.speedOwned == false and data.legacyImported == false,
			"template was " .. HttpService:JSONEncode(data)
		)

		-- A second session for a key this server already holds is refused.
		-- Across servers the same lock makes the second server wait.
		local secondOk, secondErr = pcall(function()
			return mock:StartSessionAsync(mockKey)
		end)
		expect(
			"profile_session_lock",
			not secondOk and string.find(tostring(secondErr), "already loaded", 1, true) ~= nil,
			"second session: " .. tostring(secondErr)
		)

		data.coins = 42
		data.speedOwned = true
		local savedLast = false
		local afterSave = session.OnAfterSave:Connect(function()
			savedLast = true
		end)
		session:EndSession()
		waitFor(5, function()
			return savedLast
		end)
		afterSave:Disconnect()
		local reread = mock:GetAsync(mockKey)
		expect(
			"profile_save",
			savedLast
				and not session:IsActive()
				and reread ~= nil
				and reread.Data.coins == 42
				and reread.Data.speedOwned == true,
			string.format(
				"saved=%s active=%s reread=%s",
				tostring(savedLast),
				tostring(session:IsActive()),
				if reread then HttpService:JSONEncode(reread.Data) else "nil"
			)
		)
		mock:RemoveAsync(mockKey)
	end

	-- The pass: off at 0, and with an id the attribute must match Roblox.
	if Ids.SPEED_PASS_ID <= 0 then
		expect("speed_pass", not PassService.owns(player), "SpeedPass is true with SPEED_PASS_ID at 0")
	else
		local MarketplaceService = game:GetService("MarketplaceService")
		local askOk, owned = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Ids.SPEED_PASS_ID)
		end)
		if not askOk then
			skip("speed_pass", "UserOwnsGamePassAsync failed: " .. tostring(owned))
		else
			expect(
				"speed_pass",
				PassService.owns(player) == (owned == true),
				string.format("attribute %s, Roblox says %s", tostring(PassService.owns(player)), tostring(owned))
			)
		end
	end

	-- Badge rules: off at 0, and at most one try per badge per session.
	-- With a real id this can award you the badge, which is the point.
	local badgeNotes: { string } = {}
	local badgesOk = true
	local function checkBadge(key: "FIRST_DRILL" | "DRONE_DOWN", id: number)
		local first = BadgeAwards.award(player, key)
		local second = BadgeAwards.award(player, key)
		local ok = if id <= 0
			then first == "off" and second == "off"
			else (first == "queued" or first == "already") and second == "already"
		badgesOk = badgesOk and ok
		table.insert(badgeNotes, string.format("%s %s,%s", key, first, second))
	end
	checkBadge("FIRST_DRILL", Ids.BADGE_FIRST_DRILL)
	checkBadge("DRONE_DOWN", Ids.BADGE_DRONE_DOWN)
	expect("badge_rules", badgesOk, table.concat(badgeNotes, " "))

	-- The onboarding funnel logs each step once, in order, and never an
	-- earlier step after a later one. The furthest step is in the profile.
	local profileNow = DataService.get(player)
	local savedStep = profileNow.onboardingStep
	profileNow.onboardingStep = 1
	local firstCoin = Analytics.onboarding(player, "FirstCoin")
	local repeated = Analytics.onboarding(player, "FirstCoin")
	local earlier = Analytics.onboarding(player, "Joined")
	local stepNow = profileNow.onboardingStep
	profileNow.onboardingStep = math.max(savedStep, stepNow)
	expect(
		"onboarding_once",
		firstCoin and not repeated and not earlier and stepNow == 2 and Analytics.onboardingIndex("FirstPurchase") == 5,
		string.format(
			"first=%s repeat=%s earlier=%s step=%d",
			tostring(firstCoin),
			tostring(repeated),
			tostring(earlier),
			stepNow
		)
	)

	-- Engineering at scale (m15): boot, lifetimes, state, network, guard.
	local scaleChecks = require(script:WaitForChild("scale")) :: (
		player: Player,
		helpers: {
			expect: (name: string, ok: boolean, reason: string) -> (),
			skip: (name: string, reason: string) -> (),
			waitFor: (seconds: number, predicate: () -> boolean) -> boolean,
			coinValue: (player: Player) -> number,
		}
	) -> ()
	scaleChecks(player, { expect = expect, skip = skip, waitFor = waitFor, coinValue = coinValue })

	-- The design pass (m16): upgrades, quests, streak, co-op, offers, FTUE.
	local designChecks = require(script:WaitForChild("design")) :: (
		player: Player,
		helpers: {
			expect: (name: string, ok: boolean, reason: string) -> (),
			skip: (name: string, reason: string) -> (),
			waitFor: (seconds: number, predicate: () -> boolean) -> boolean,
			coinValue: (player: Player) -> number,
		}
	) -> ()
	designChecks(player, { expect = expect, skip = skip, waitFor = waitFor, coinValue = coinValue })

	-- The live season (m17): flags, kill switches, the calendar, metrics.
	local liveChecks = require(script:WaitForChild("live")) :: (
		player: Player,
		helpers: {
			expect: (name: string, ok: boolean, reason: string) -> (),
			skip: (name: string, reason: string) -> (),
			waitFor: (seconds: number, predicate: () -> boolean) -> boolean,
			coinValue: (player: Player) -> number,
		}
	) -> ()
	liveChecks(player, { expect = expect, skip = skip, waitFor = waitFor, coinValue = coinValue })

	local dataStore = DataService.store()
	if dataStore == nil then
		-- DataStores only open in a published place with Studio access to
		-- API services turned on. That is the place, not the code.
		local reason = "DataStores are unavailable in this place"
		skip("datastore_roundtrip", reason)
		skip("receipt_idempotent", reason)
		skip("receipt_saved_with_coins", reason)
	else
		local saved = DataService.save(player)
		local profile = DataService.get(player)
		local stored = DataService.readSaved(player.UserId)
		expect(
			"datastore_roundtrip",
			saved
				and stored ~= nil
				and stored.coins == profile.coins
				and stored.speedOwned == profile.speedOwned
				and stored.legacyImported == true,
			string.format(
				"saved=%s stored=%s",
				tostring(saved),
				if stored then HttpService:JSONEncode(stored) else "nil"
			)
		)

		if Ids.COIN_PACK_PRODUCT_ID <= 0 then
			local reason = "set COIN_PACK_PRODUCT_ID in Ids.local.luau"
			skip("receipt_idempotent", reason)
			skip("receipt_saved_with_coins", reason)
			print("TEST SUITE DONE")
			return
		end
		local beforeCoins = coinValue(player)
		local purchaseId = "t" .. string.gsub(HttpService:GenerateGUID(false), "-", "")
		local receipt = {
			PurchaseId = purchaseId,
			PlayerId = player.UserId,
			ProductId = Ids.COIN_PACK_PRODUCT_ID,
		}
		local first = MonetizationService.process(receipt)
		local mid = coinValue(player)
		local second = MonetizationService.process(receipt)
		local afterCoins = coinValue(player)
		local granted = Enum.ProductPurchaseDecision.PurchaseGranted
		expect(
			"receipt_idempotent",
			first == granted and second == granted and mid == beforeCoins + Config.COIN_PACK_COINS and afterCoins == mid,
			string.format(
				"first=%s second=%s coins %d -> %d -> %d product=%d",
				tostring(first),
				tostring(second),
				beforeCoins,
				mid,
				afterCoins,
				Ids.COIN_PACK_PRODUCT_ID
			)
		)

		-- The purchase id must be saved in the same record as the coins, so a
		-- server that stops after the save still knows the receipt was paid.
		-- The old separate r_<purchaseId> row must not be written any more.
		local savedAfter = DataService.readSaved(player.UserId)
		local savedCount = 0
		if savedAfter ~= nil then
			for _, id in savedAfter.recentPurchaseIds do
				if id == purchaseId then
					savedCount += 1
				end
			end
		end
		local oldRowOk, oldRow = pcall(function()
			return dataStore:GetAsync("r_" .. purchaseId)
		end)
		expect(
			"receipt_saved_with_coins",
			savedAfter ~= nil
				and savedCount == 1
				and savedAfter.coins == afterCoins
				and oldRowOk
				and oldRow == nil
				and #DataService.get(player).recentPurchaseIds <= 50,
			string.format(
				"saved=%s count=%d oldRowOk=%s oldRow=%s",
				if savedAfter then HttpService:JSONEncode(savedAfter) else "nil",
				savedCount,
				tostring(oldRowOk),
				tostring(oldRow)
			)
		)
	end

	print("TEST SUITE DONE")
end

return run
