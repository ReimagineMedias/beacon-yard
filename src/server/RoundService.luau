--!strict

-- The round is a small state machine: Idle, then Active, then Cooldown,
-- then Idle again. Only the server changes the phase. Each change is
-- published twice: as workspace attributes (RoundPhase and RoundEndsAt)
-- that any script can read, and on the RoundState remote so the HUD can
-- count down. While the drill is active the gates slide open on X with a
-- one-second Quad Out tween, the lighting jumps to a later, redder clock,
-- and the drone is switched on. Clients only watch. A player still alive
-- when the drill ends gets the survival bonus, the SurvivedDrill funnel
-- step and the FIRST_DRILL badge.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local serverFolder = script.Parent
if serverFolder == nil then
	error("RoundService is not parented")
end

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")

local function childModule(parent: Instance, name: string): ModuleScript
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " must be a ModuleScript")
	end
	return child
end

local Types = require(sharedFolder:WaitForChild("Types"))
local Config = require(childModule(sharedFolder, "Config")) :: {
	ROUND_SECONDS: number,
	COOLDOWN_SECONDS: number,
	SURVIVAL_BONUS: number,
}
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}
local Analytics = require(childModule(serverFolder, "Analytics")) :: {
	log: (player: Player, eventName: string, value: number?) -> (),
	onboarding: (player: Player, step: "StartedDrill" | "SurvivedDrill" | "FirstPurchase") -> boolean,
	coinSource: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
	coinSink: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
}
local BadgeAwards = require(childModule(serverFolder, "BadgeAwards")) :: {
	award: (player: Player, key: "FIRST_DRILL" | "DRONE_DOWN") -> string,
}
local DataService = require(childModule(serverFolder, "DataService")) :: {
	addCoins: (player: Player, amount: number) -> number,
}
local AnnounceService = require(childModule(serverFolder, "AnnounceService")) :: {
	say: (text: string) -> (),
}

type RoundPhase = Types.RoundPhase

-- What start needs from its deps: the yard's parts, and the two enemies,
-- which the drill switches on and off. RoundService requires neither enemy
-- for anything else, so the enemies could depend on the round later
-- without a cycle.
type Deps = {
	MapBuilder: { handles: () -> { beaconPrompt: ProximityPrompt, gateLeft: BasePart, gateRight: BasePart } },
	DroneService: { setActive: (boolean) -> () },
	CrawlerService: { setActive: (boolean) -> () },
}

local GATE_STUD_OFFSET = 9
local GATE_TWEEN_SECONDS = 1
local GATE_TWEEN = TweenInfo.new(GATE_TWEEN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local RoundService = {}
RoundService.deps = {
	"AnnounceService",
	"Analytics",
	"BadgeAwards",
	"CrawlerService",
	"DataService",
	"DroneService",
	"MapBuilder",
	"Remotes",
}

local started = false

function RoundService.requestStart(_player: Player) end

-- Tests shorten the phases with workspace attributes. The game never
-- sets them, so Play uses the Config numbers.
local function positiveOverride(name: string): number?
	local override = workspace:GetAttribute(name)
	if typeof(override) == "number" and override > 0 then
		return override
	end
	return nil
end

local function publish(phase: RoundPhase, endsAt: number)
	Remotes.get("RoundState"):FireAllClients(phase, endsAt)
	workspace:SetAttribute("RoundPhase", phase)
	workspace:SetAttribute("RoundEndsAt", endsAt)
end

local function waitUntil(endsAt: number)
	while workspace:GetServerTimeNow() < endsAt do
		local remaining = endsAt - workspace:GetServerTimeNow()
		task.wait(math.clamp(remaining, 0.05, 0.25))
	end
end

local function awardSurvival()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid: Humanoid? = nil
		if character then
			humanoid = character:FindFirstChildOfClass("Humanoid")
		end
		if humanoid and humanoid.Health > 0 then
			local balance = DataService.addCoins(player, Config.SURVIVAL_BONUS)
			Analytics.coinSource(
				player,
				Config.SURVIVAL_BONUS,
				balance,
				Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
				"SurvivalBonus"
			)
			Analytics.onboarding(player, "SurvivedDrill")
			BadgeAwards.award(player, "FIRST_DRILL")
		end
	end
end

function RoundService.start(deps: Deps)
	if started then
		return
	end
	started = true

	local map = deps.MapBuilder.handles()
	local prompt = map.beaconPrompt
	local gateLeft = map.gateLeft
	local gateRight = map.gateRight
	-- Both enemies switch on and off with the drill.
	local function setEnemiesActive(on: boolean)
		deps.DroneService.setActive(on)
		deps.CrawlerService.setActive(on)
	end
	local closedLeft = gateLeft.CFrame
	local closedRight = gateRight.CFrame
	local openLeft = closedLeft + Vector3.new(-GATE_STUD_OFFSET, 0, 0)
	local openRight = closedRight + Vector3.new(GATE_STUD_OFFSET, 0, 0)
	local gateTweens: { Tween } = {}
	local phase: RoundPhase = "Idle"
	local busy = false
	local idleClock = Lighting.ClockTime
	local idleAmbient = Lighting.Ambient
	local drillAmbient = Color3.fromRGB(158, 96, 78)

	local function setDrillLight(on: boolean)
		Lighting.ClockTime = if on then 18.4 else idleClock
		Lighting.Ambient = if on then drillAmbient else idleAmbient
	end

	local function tweenGates(open: boolean)
		for _, tween in gateTweens do
			tween:Cancel()
		end
		table.clear(gateTweens)

		local leftTarget = if open then openLeft else closedLeft
		local rightTarget = if open then openRight else closedRight
		local leftTween = TweenService:Create(gateLeft, GATE_TWEEN, { CFrame = leftTarget })
		local rightTween = TweenService:Create(gateRight, GATE_TWEEN, { CFrame = rightTarget })
		table.insert(gateTweens, leftTween)
		table.insert(gateTweens, rightTween)
		leftTween:Play()
		rightTween:Play()
	end

	local function runRound()
		prompt.Enabled = false

		local activeSeconds = positiveOverride("TestRoundSeconds") or Config.ROUND_SECONDS
		local activeEnds = workspace:GetServerTimeNow() + activeSeconds
		phase = "Active"
		publish(phase, activeEnds)
		for _, player in Players:GetPlayers() do
			Analytics.log(player, "round_started", activeSeconds)
			Analytics.onboarding(player, "StartedDrill")
		end
		Remotes.get("Feedback"):FireAllClients("start", "Drill started")
		pcall(AnnounceService.say, "Drill started")
		tweenGates(true)
		setDrillLight(true)
		setEnemiesActive(true)
		waitUntil(activeEnds)

		awardSurvival()

		local cooldownSeconds = positiveOverride("TestCooldownSeconds") or Config.COOLDOWN_SECONDS
		local cooldownEnds = workspace:GetServerTimeNow() + cooldownSeconds
		phase = "Cooldown"
		publish(phase, cooldownEnds)
		tweenGates(false)
		setDrillLight(false)
		setEnemiesActive(false)
		waitUntil(cooldownEnds)

		phase = "Idle"
		publish(phase, workspace:GetServerTimeNow())
		prompt.Enabled = true
	end

	prompt.Enabled = phase == "Idle"
	publish(phase, workspace:GetServerTimeNow())

	local function beginRound()
		if busy or phase ~= "Idle" then
			return
		end
		busy = true
		task.spawn(function()
			runRound()
			busy = false
		end)
	end

	function RoundService.requestStart(_player: Player)
		beginRound()
	end

	prompt.Triggered:Connect(function(player: Player)
		RoundService.requestStart(player)
	end)
end

return RoundService
