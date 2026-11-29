--!strict

-- Tiered upgrades and the Rebuild loop (m16), the progression lesson's
-- game half. Two tracks live in data/upgrades.json:
--
--   Wrench       each tier adds effectPerTier damage to every swing.
--   DroneShield  each tier gives effectPerTier shield charges when a drill
--                starts, on top of a bought Shield.
--
-- A tier's price follows the track's curve (ProgressionCurves.stepCost
-- through EconomyModel.upgradeCost), so a designer changes the curve, not
-- a hand-typed table. When the Wrench reaches prestige.json's
-- requiredTier, the player may Rebuild the yard: earned coins and tiers go
-- back to 0 (ProgressionCurves.applyPrestige), and they keep a marker and a
-- lasting pickup bonus of coinBonusPercent per rebuild. Coins bought with
-- Robux (boughtCoins) are never destroyed, so the Rebuild keeps them. The marker shows
-- as the Prestige attribute, which the HUD and a nameplate read.
--
-- Requests arrive on the Upgrade remote ("Wrench", "DroneShield" or
-- "Rebuild") behind RemoteGuard. Every coin spent is an economy sink event.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinSplit = require(Shared:WaitForChild("CoinSplit"))
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))
local EconomyModel = require(Shared:WaitForChild("EconomyModel"))
local ProgressionCurves = require(Shared:WaitForChild("ProgressionCurves"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local GameEvents = require(script.Parent.GameEvents)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Remotes = require(script.Parent.Remotes)
local FlagService = require(script.Parent.FlagService)

export type Track = "Wrench" | "DroneShield"
export type Result = "bought" | "maxed" | "poor" | "unknown" | "rebuilt" | "locked" | "off"

local UpgradeService = {}
UpgradeService.deps = { "Analytics", "DataService", "FlagService", "RemoteGuard", "Remotes" }

local started = false

local function tierOf(player: Player, track: string): number
	local data = DataService.tryGet(player)
	if data == nil then
		return 0
	end
	return if track == "Wrench" then data.wrenchTier else data.shieldTier
end

-- The current tier of a track.
function UpgradeService.tier(player: Player, track: Track): number
	return tierOf(player, track)
end

-- True once the wrench has gone WRENCH_REPAIR_EVERY drills unrepaired.
function UpgradeService.worn(player: Player): boolean
	local data = DataService.tryGet(player)
	return data ~= nil and data.wrenchTier > 0 and data.wrenchWear >= Config.WRENCH_REPAIR_EVERY
end

-- Coins for the next tier of track, or nil at the top.
function UpgradeService.nextCost(player: Player, track: Track): number?
	local row = Content.upgrade(track)
	local tier = tierOf(player, track)
	if tier >= row.maxTier then
		return nil
	end
	return EconomyModel.upgradeCost(row, tier + 1)
end

-- The wrench's damage for this player: the base plus every tier, or the
-- base alone while the wrench is worn.
function UpgradeService.wrenchDamage(player: Player): number
	if UpgradeService.worn(player) then
		return Config.WRENCH_DAMAGE
	end
	return Config.WRENCH_DAMAGE + tierOf(player, "Wrench") * Content.upgrade("Wrench").effectPerTier
end

-- Shield charges the DroneShield track gives at the start of a drill.
function UpgradeService.drillShields(player: Player): number
	return tierOf(player, "DroneShield") * Content.upgrade("DroneShield").effectPerTier
end

-- How many times a coin pickup pays, from rebuilds: 1.1 after one rebuild.
function UpgradeService.coinBonus(player: Player): number
	local data = DataService.tryGet(player)
	local rebuilds = if data ~= nil then data.prestigeCount else 0
	return 1 + rebuilds * Content.prestige("Rebuild").coinBonusPercent / 100
end

local function feedback(player: Player, kind: "buy" | "deny" | "toast", text: string)
	Remotes.get("Feedback"):FireClient(player, kind, text)
end

-- The rebuild marker: a small "Rebuilt N" tag over the player's head, so
-- other players see who has rebuilt the yard. Cosmetic only.
local function mark(player: Player)
	local character = player.Character
	local head = if character then character:FindFirstChild("Head") else nil
	local rebuilds = player:GetAttribute("Prestige")
	if head == nil or typeof(rebuilds) ~= "number" or rebuilds <= 0 then
		return
	end
	local existing = head:FindFirstChild("RebuildMarker")
	if existing ~= nil then
		existing:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "RebuildMarker"
	gui.Size = UDim2.fromOffset(110, 22)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(232, 184, 74)
	text.TextStrokeTransparency = 0.4
	text.Text = string.format("Rebuilt %d", rebuilds)
	text.Parent = gui
	gui.Parent = head
end

function UpgradeService.buy(player: Player, track: Track): Result
	local data = DataService.tryGet(player)
	if data == nil then
		return "unknown"
	end
	-- Kill switch (m17): upgrades_enabled = false.
	if not FlagService.enabled("upgrades") then
		feedback(player, "deny", LiveFlags.pausedMessage("upgrades"))
		return "off"
	end
	local cost = UpgradeService.nextCost(player, track)
	if cost == nil then
		feedback(player, "deny", "Already at the top tier")
		return "maxed"
	end
	if not DataService.trySpend(player, cost) then
		feedback(player, "deny", "Not enough coins")
		return "poor"
	end
	local tier = tierOf(player, track) + 1
	if track == "Wrench" then
		data.wrenchTier = tier
	else
		data.shieldTier = tier
	end
	DataService.syncState(player)
	-- One sku per tier, so the Economy dashboard shows where players stop.
	local sku = string.format("%sTier_%d", if track == "Wrench" then "Wrench" else "Shield", tier)
	Analytics.coinSink(player, cost, data.coins, Enum.AnalyticsEconomyTransactionType.Shop.Name, sku)
	GameEvents.fire(player, "upgrade")
	feedback(player, "buy", string.format("%s tier %d", Content.upgrade(track).label, tier))
	return "bought"
end

export type RepairResult = "repaired" | "fine" | "poor" | "unknown"

-- Pays Config.WRENCH_REPAIR_COST to reset the wrench's wear. A wrench
-- with no wear, or no upgrades, needs nothing.
function UpgradeService.repair(player: Player): RepairResult
	local data = DataService.tryGet(player)
	if data == nil then
		return "unknown"
	end
	if data.wrenchWear <= 0 or data.wrenchTier <= 0 then
		feedback(player, "deny", "The wrench is fine")
		return "fine"
	end
	if not DataService.trySpend(player, Config.WRENCH_REPAIR_COST) then
		feedback(player, "deny", "Not enough coins")
		return "poor"
	end
	data.wrenchWear = 0
	DataService.syncState(player)
	Analytics.coinSink(
		player,
		Config.WRENCH_REPAIR_COST,
		data.coins,
		Enum.AnalyticsEconomyTransactionType.Shop.Name,
		"WrenchRepair"
	)
	feedback(player, "buy", "Wrench repaired")
	return "repaired"
end

-- Counts one drill of wear on an upgraded wrench (DrillDirector). Returns
-- true on the drill that wears it out, so the player can be told once.
function UpgradeService.addWear(player: Player): boolean
	local data = DataService.tryGet(player)
	if data == nil or data.wrenchTier <= 0 then
		return false
	end
	data.wrenchWear += 1
	DataService.syncState(player)
	return data.wrenchWear == Config.WRENCH_REPAIR_EVERY
end

-- Rebuild the yard: allowed once the Wrench reaches the required tier.
function UpgradeService.rebuild(player: Player): Result
	local data = DataService.tryGet(player)
	if data == nil then
		return "unknown"
	end
	local profile: ProgressionCurves.ProgressionProfile = {
		coins = data.coins,
		wrenchTier = data.wrenchTier,
		shieldTier = data.shieldTier,
		prestigeCount = data.prestigeCount,
		markers = data.markers,
		onboardingStep = data.onboardingStep,
		speedPassOwned = player:GetAttribute("SpeedPass") == true,
		recentPurchaseIds = data.recentPurchaseIds,
	}
	if not FlagService.enabled("upgrades") then
		feedback(player, "deny", LiveFlags.pausedMessage("upgrades"))
		return "off"
	end
	-- Earned coins reset; bought coins stay (CoinSplit).
	local keptCoins, keptBought = CoinSplit.rebuild(data.coins, data.boughtCoins)
	local spent = data.coins - keptCoins
	if not ProgressionCurves.applyPrestige(profile, Content.prestige("Rebuild").requiredTier) then
		feedback(player, "deny", "Max out the wrench first")
		return "locked"
	end
	-- A rebuild resets earned coins, both tiers, the wrench's wear and Speed,
	-- and keeps bought coins, the onboarding step, purchase ids and the Speed
	-- Pass (Robux). applyPrestige zeroes every coin, so the bought ones are
	-- put back: they were paid for with Robux.
	profile.coins = keptCoins
	DataService.addCoins(player, profile.coins - data.coins)
	data.boughtCoins = keptBought
	data.wrenchTier = profile.wrenchTier
	data.shieldTier = profile.shieldTier
	data.prestigeCount = profile.prestigeCount
	data.wrenchWear = 0
	DataService.setSpeedOwned(player, false)
	DataService.applySpeed(player)
	player:SetAttribute("Prestige", data.prestigeCount)
	mark(player)
	DataService.syncState(player)
	if spent > 0 then
		Analytics.coinSink(player, spent, data.coins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Rebuild")
	end
	Analytics.log(player, "yard_rebuilt", data.prestigeCount)
	local text = string.format(
		"Yard rebuilt (%d). Pickups pay +%d%%",
		data.prestigeCount,
		math.floor((UpgradeService.coinBonus(player) - 1) * 100 + 0.5)
	)
	if keptBought > 0 then
		text ..= string.format(", your %d bought coins are kept", keptBought)
	end
	feedback(player, "toast", text)
	return "rebuilt"
end

function UpgradeService.start()
	if started then
		return
	end
	started = true
	RemoteGuard.connect("Upgrade", function(player: Player, choice: unknown)
		if choice == "Rebuild" then
			UpgradeService.rebuild(player)
		elseif choice == "Wrench" or choice == "DroneShield" then
			UpgradeService.buy(player, choice)
		end
	end)
	-- The marker survives rejoining and respawning.
	local Players = game:GetService("Players")
	local function join(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(mark, player)
		end)
		local data = DataService.tryGet(player)
		if data ~= nil and data.prestigeCount > 0 then
			player:SetAttribute("Prestige", data.prestigeCount)
			mark(player)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
end

return UpgradeService
