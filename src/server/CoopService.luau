--!strict

-- The two-player beacon repair (m16), the designing-for-groups lesson's
-- game half. Two levers stand across the beacon ring, about 40 studs
-- apart, too far for one player. The beacon is repaired when two different
-- players pull one lever each within CoopRules.WINDOW_SECONDS (the
-- designing-for-groups challenge's rules, finished). Both pullers get
-- Config.CREW_BONUS, logged as the coin source CrewRepair, and a "repair"
-- game event for the quest board.
--
-- A lever that another player pulled within the pair window cannot be
-- taken over: the second pull is refused ("That lever is already held"),
-- so a griefer cannot keep resetting the first player's pull. The same
-- player may pull again. While a lever is held its part carries the
-- LeverHeldUntil attribute (server time) and a HeldGlow light, set here on
-- the server, so every client sees which lever waits without client code.
--
-- The repair is a bonus between drills, never a gate: the lever prompts
-- show only with at least two players in the server and while no drill is
-- Active, and nothing waits on them. They are rechecked when a player
-- joins or leaves and on every phase change. A drill rattles the beacon
-- again when it ends (the BeaconDamaged attribute), and a repair needs a
-- rattled beacon, so one pair cannot farm the bonus between drills.
-- Alone in the server the prompts stay hidden (CoopRules.available),
-- because a job you cannot finish is worse than no job. Co-play matters
-- beyond fun: intentional co-play days are one of the signals Roblox's
-- recommendations weigh.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CoopRules = require(Shared:WaitForChild("CoopRules"))
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local GameEvents = require(script.Parent.GameEvents)
local PlayerState = require(script.Parent.PlayerState)
local Remotes = require(script.Parent.Remotes)
local FlagService = require(script.Parent.FlagService)
local SeasonService = require(script.Parent.SeasonService)

local CoopService = {}
CoopService.deps = {
	"Analytics",
	"DataService",
	"FlagService",
	"MapBuilder",
	"PlayerState",
	"Remotes",
	"SeasonService",
}

local levers: CoopRules.Levers = {}
local started = false
local prompts: { left: ProximityPrompt, right: ProximityPrompt }? = nil

local function roundPhase(): string
	local value = workspace:GetAttribute("RoundPhase")
	return if typeof(value) == "string" then value else "Idle"
end

-- The lever part a prompt sits on.
local function leverPart(side: "left" | "right"): BasePart?
	local found = if prompts ~= nil then prompts[side].Parent else nil
	if found ~= nil and found:IsA("BasePart") then
		return found
	end
	return nil
end

-- Makes one lever part show what `levers` says: the attribute and the
-- glow while its pull is still inside the window, neither otherwise.
local function showSide(side: "left" | "right", pull: CoopRules.Pull?, now: number)
	local part = leverPart(side)
	if part == nil then
		return
	end
	local heldUntil = if pull ~= nil then pull.at + CoopRules.WINDOW_SECONDS else nil
	local held = heldUntil ~= nil and heldUntil > now
	part:SetAttribute("LeverHeldUntil", if held then heldUntil else nil)
	local light = part:FindFirstChild("HeldGlow")
	if held and light == nil then
		local made = Instance.new("PointLight")
		made.Name = "HeldGlow"
		made.Color = Color3.fromRGB(255, 196, 77)
		made.Range = 14
		made.Brightness = 3
		made.Parent = part
		light = made
	end
	if light ~= nil and light:IsA("PointLight") then
		light.Enabled = held
	end
end

local function showHeld()
	local now = workspace:GetServerTimeNow()
	showSide("left", levers.left, now)
	showSide("right", levers.right, now)
end

-- Shows the lever prompts only with enough players and no drill running.
-- A player who is leaving still counts in GetPlayers during
-- PlayerRemoving, so the caller names them.
local function refreshPrompts(leaving: Player?)
	local count = #Players:GetPlayers()
	if leaving ~= nil then
		count -= 1
	end
	local on = CoopRules.available(count) and roundPhase() ~= "Active"
	if prompts ~= nil then
		prompts.left.Enabled = on
		prompts.right.Enabled = on
	end
	if not on then
		levers = {}
		showHeld()
	end
end

local function present(): { [number]: boolean }
	local set: { [number]: boolean } = {}
	for _, player in Players:GetPlayers() do
		set[player.UserId] = true
	end
	return set
end

-- True while the beacon waits for a repair.
function CoopService.damaged(): boolean
	return workspace:GetAttribute("BeaconDamaged") == true
end

function CoopService.setDamaged(on: boolean)
	workspace:SetAttribute("BeaconDamaged", on)
	PlayerState.setAll("beaconDamaged", on)
	levers = {}
	showHeld()
end

local function toast(player: Player, text: string)
	Remotes.get("Feedback"):FireClient(player, "toast", text)
end

local function reward(userIds: { number })
	-- Repair weeks of the season (m17) multiply the reward.
	local coins = math.floor(Config.CREW_BONUS * SeasonService.repairMultiplier() + 0.5)
	for _, userId in userIds do
		local player = Players:GetPlayerByUserId(userId)
		if player ~= nil then
			local balance = DataService.addCoins(player, coins)
			Analytics.coinSource(
				player,
				coins,
				balance,
				Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
				"CrewRepair"
			)
			Analytics.log(player, "beacon_repaired", coins)
			GameEvents.fire(player, "repair")
			Remotes.get("Feedback"):FireClient(player, "coin", string.format("+%d", coins))
		end
	end
	Remotes.get("Feedback"):FireAllClients("toast", "Beacon repaired together")
end

-- One lever pull. Returns "solo", "fine" (nothing to repair), "held" (the
-- lever is held by another player), "waiting" (the other lever is still
-- free) or "repaired".
function CoopService.pull(player: Player, lever: "left" | "right", now: number): string
	-- Kill switch (m17): coop_enabled = false in Experience Configs.
	if not FlagService.enabled("coop") then
		toast(player, LiveFlags.pausedMessage("coop"))
		return "off"
	end
	if not CoopRules.available(#Players:GetPlayers()) then
		toast(player, "This repair needs two players")
		return "solo"
	end
	if not CoopService.damaged() then
		toast(player, "The beacon is fine")
		return "fine"
	end
	local current = levers[lever]
	if current ~= nil and current.userId ~= player.UserId and now - current.at <= CoopRules.WINDOW_SECONDS then
		toast(player, "That lever is already held")
		return "held"
	end
	levers = CoopRules.pull(levers, lever, player.UserId, now)
	showHeld()
	-- The glow ends when the window does, unless a new pull keeps it.
	task.delay(CoopRules.WINDOW_SECONDS + 0.05, showHeld)
	if CoopRules.isRepaired(levers, now, present()) then
		local left = levers.left
		local right = levers.right
		CoopService.setDamaged(false)
		if left ~= nil and right ~= nil then
			reward({ left.userId, right.userId })
		end
		return "repaired"
	end
	toast(player, "Holding. Someone pull the other lever!")
	return "waiting"
end

function CoopService.start(deps: {
	MapBuilder: { handles: () -> { leverPrompts: { left: ProximityPrompt, right: ProximityPrompt } } },
})
	if started then
		return
	end
	started = true
	local found = deps.MapBuilder.handles().leverPrompts
	prompts = found
	-- A new server starts with a rattled beacon, so the first pair of
	-- players can repair it before the first drill.
	CoopService.setDamaged(true)
	found.left.Triggered:Connect(function(player: Player)
		CoopService.pull(player, "left", workspace:GetServerTimeNow())
	end)
	found.right.Triggered:Connect(function(player: Player)
		CoopService.pull(player, "right", workspace:GetServerTimeNow())
	end)
	Players.PlayerAdded:Connect(function()
		refreshPrompts(nil)
	end)
	Players.PlayerRemoving:Connect(function(leaving: Player)
		refreshPrompts(leaving)
	end)
	-- Every phase change: the drill ends, the beacon is rattled again.
	local lastPhase = roundPhase()
	workspace:GetAttributeChangedSignal("RoundPhase"):Connect(function()
		local phase = roundPhase()
		if phase == "Cooldown" and lastPhase == "Active" then
			CoopService.setDamaged(true)
		end
		lastPhase = phase
		refreshPrompts(nil)
	end)
	refreshPrompts(nil)
end

return CoopService
