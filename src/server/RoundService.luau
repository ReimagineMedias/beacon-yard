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
--
-- From m16 the round also keeps score for the offers: it notes who died
-- during Active (Humanoid.Died) and the health of each player still alive
-- when the drill ends. When the phase becomes Cooldown it fires
-- RoundService.drillEnded with { downed, endHealth } for every player.
-- OfferService listens, so the round knows nothing about offers.
--
-- It also runs the difficulty. waveIndex goes up by one every drill, and
-- WaveCurve.waveSpec(waveIndex, players) says how many drones and crawlers
-- the drill gets and how fast the drones are; every third wave is a
-- breather. The spec goes to DroneService and CrawlerService through
-- setWave just before they switch on. The telemetry is two events:
-- round_death (seconds into the drill) when a player dies during Active,
-- and round_survived (health left) in awardSurvival, both with the field
-- "Wave <n>". After each drill the survival rate and the median death time
-- are classified (WaveCurve) and logged as one event, wave_balance (value:
-- the wave number, fields: the verdict and "Wave <n>"), so the curve can be
-- retuned from data. waveIndex goes back to 0 when the server empties and
-- when no drill has started for Config.WAVE_IDLE_RESET_SECONDS, so a quiet
-- server does not hand a new player wave 40.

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
local Signal = require(sharedFolder:WaitForChild("Signal"))
local WaveCurve = require(sharedFolder:WaitForChild("WaveCurve"))
local Config = require(childModule(sharedFolder, "Config")) :: {
	ROUND_SECONDS: number,
	COOLDOWN_SECONDS: number,
	SURVIVAL_BONUS: number,
	WAVE_IDLE_RESET_SECONDS: number,
}
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}
local Analytics = require(childModule(serverFolder, "Analytics")) :: {
	log: (player: Player, eventName: string, value: number?, fields: { string }?) -> (),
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
-- From m16: waves, shields, wrench wear and balance logs run just
-- before the enemies switch on and right after the survival bonus.
local DrillDirector = require(script.Parent.DrillDirector)

type RoundPhase = Types.RoundPhase

-- How one player's drill ended: downed when they died at any point during
-- Active, and the health they had at the end (0 if not alive).
export type DrillResult = { downed: boolean, endHealth: number }

-- What start needs from its deps: the yard's parts, and the two enemies,
-- which the drill switches on and off. RoundService requires neither enemy
-- for anything else, so the enemies could depend on the round later
-- without a cycle.
type Deps = {
	MapBuilder: { handles: () -> { beaconPrompt: ProximityPrompt, gateLeft: BasePart, gateRight: BasePart } },
	DroneService: { setActive: (boolean) -> (), setWave: (WaveCurve.WaveSpec) -> () },
	CrawlerService: { setActive: (boolean) -> (), setWave: (WaveCurve.WaveSpec) -> () },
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
	"MetricsFeed",
	"Remotes",
	"UpgradeService",
}

local started = false

-- The share of players a wave should let survive (the target band).
local TARGET_SURVIVAL_MIN = 0.5
local TARGET_SURVIVAL_MAX = 0.9

-- Drills run so far in this server; the wave number of the drill now running.
local waveIndex = 0
-- When the last drill started (server time), for the idle reset.
local lastDrillStartedAt: number? = nil

-- Fires once per drill, as the phase becomes Cooldown, with each player's
-- result. Players who left before then are not in the table.
RoundService.drillEnded = Signal.new() :: Signal.Signal<{ [Player]: DrillResult }>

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

-- Pays the survival bonus and returns each living player's health.
local function awardSurvival(wave: number): { [Player]: number }
	local endHealth: { [Player]: number } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid: Humanoid? = nil
		if character then
			humanoid = character:FindFirstChildOfClass("Humanoid")
		end
		if humanoid and humanoid.Health > 0 then
			endHealth[player] = humanoid.Health
			Analytics.log(player, "round_survived", humanoid.Health, { "Wave " .. wave })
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
	return endHealth
end

-- Starts noting deaths. Each player's current humanoid is watched, and a
-- new character during the drill (a respawn) is watched too. Every death
-- logs round_death with the seconds since the drill began. Returns the
-- set of players who died, each one's first death time in seconds, and a
-- function that stops watching.
local function watchDeaths(
	activeStartedAt: number,
	wave: number
): ({ [Player]: boolean }, { [Player]: number }, () -> ())
	local died: { [Player]: boolean } = {}
	local deathSeconds: { [Player]: number } = {}
	local connections: { RBXScriptConnection } = {}
	local function watchCharacter(player: Player, character: Model)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil then
			return
		end
		table.insert(
			connections,
			humanoid.Died:Connect(function()
				local seconds = workspace:GetServerTimeNow() - activeStartedAt
				died[player] = true
				if deathSeconds[player] == nil then
					deathSeconds[player] = seconds
				end
				Analytics.log(player, "round_death", seconds, { "Wave " .. wave })
			end)
		)
	end
	local function watchPlayer(player: Player)
		if player.Character ~= nil then
			watchCharacter(player, player.Character)
		end
		table.insert(
			connections,
			player.CharacterAdded:Connect(function(character: Model)
				watchCharacter(player, character)
			end)
		)
	end
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	return died, deathSeconds, function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

local function median(values: { number }): number?
	if #values == 0 then
		return nil
	end
	local sorted = table.clone(values)
	table.sort(sorted)
	local middle = (#sorted + 1) / 2
	return (sorted[math.floor(middle)] + sorted[math.ceil(middle)]) / 2
end

-- Classifies the drill that just ended ("too_hard", "too_easy" or "in_band")
-- from the share of starters who lived and the median first-death time, and
-- logs it for every player as wave_balance. Nothing when nobody started the
-- drill.
local function logBalance(
	wave: number,
	starters: number,
	died: { [Player]: boolean },
	deathSeconds: { [Player]: number }
)
	if starters == 0 then
		return
	end
	local deaths = 0
	local times: { number } = {}
	for player in died do
		deaths += 1
		local seconds = deathSeconds[player]
		if seconds ~= nil then
			table.insert(times, seconds)
		end
	end
	local verdict = WaveCurve.classifyTelemetry(
		{ survivalRate = math.max(0, starters - deaths) / starters, medianDeathSeconds = median(times) },
		TARGET_SURVIVAL_MIN,
		TARGET_SURVIVAL_MAX
	)
	print(string.format("[Balance] wave %d: %s", wave, verdict))
	for _, player in Players:GetPlayers() do
		Analytics.log(player, "wave_balance", wave, { verdict, "Wave " .. wave })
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
		local activeStartedAt = workspace:GetServerTimeNow()
		local activeEnds = activeStartedAt + activeSeconds
		if lastDrillStartedAt ~= nil and activeStartedAt - lastDrillStartedAt >= Config.WAVE_IDLE_RESET_SECONDS then
			waveIndex = 0
		end
		lastDrillStartedAt = activeStartedAt
		waveIndex += 1
		local wave = waveIndex
		local spec = WaveCurve.waveSpec(waveIndex, #Players:GetPlayers())
		local waveText = if spec.isBreather
			then string.format("Wave %d: a breather", waveIndex)
			else string.format("Wave %d", waveIndex)
		phase = "Active"
		publish(phase, activeEnds)
		for _, player in Players:GetPlayers() do
			Analytics.log(player, "round_started", activeSeconds)
			Analytics.onboarding(player, "StartedDrill")
		end
		Remotes.get("Feedback"):FireAllClients("start", "Drill started. " .. waveText)
		pcall(AnnounceService.say, "Drill started. " .. waveText)
		tweenGates(true)
		setDrillLight(true)
		DrillDirector.beforeDrill(waveIndex)
		local starters = 0
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if humanoid ~= nil and humanoid.Health > 0 then
				starters += 1
			end
		end
		local died, deathSeconds, stopWatching = watchDeaths(activeStartedAt, wave)
		deps.DroneService.setWave(spec)
		deps.CrawlerService.setWave(spec)
		setEnemiesActive(true)
		waitUntil(activeEnds)

		stopWatching()
		local endHealth = awardSurvival(wave)
		DrillDirector.afterDrill()
		logBalance(wave, starters, died, deathSeconds)

		local cooldownSeconds = positiveOverride("TestCooldownSeconds") or Config.COOLDOWN_SECONDS
		local cooldownEnds = workspace:GetServerTimeNow() + cooldownSeconds
		phase = "Cooldown"
		publish(phase, cooldownEnds)
		local results: { [Player]: DrillResult } = {}
		for _, player in Players:GetPlayers() do
			local health = endHealth[player]
			results[player] = {
				downed = died[player] == true or health == nil,
				endHealth = health or 0,
			}
		end
		RoundService.drillEnded:Fire(results)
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

	-- An empty server starts again at wave 1. The leaving player is still
	-- listed while PlayerRemoving runs, so look one step later.
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if #Players:GetPlayers() == 0 then
				waveIndex = 0
			end
		end)
	end)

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
