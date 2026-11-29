--!strict

-- What happens around each drill from m16, kept out of RoundService so the
-- round stays a small state machine. RoundService calls beforeDrill just
-- before the enemies switch on and afterDrill right after the survival
-- bonus. The wave itself (how many enemies, how fast) is RoundService's
-- job, from WaveCurve.
--
-- beforeDrill(drill)
--   Publishes the drill number (workspace attribute DrillNumber), counts it
--   for the metrics, and gives every player the DroneShield track's shield
--   charges.
--
-- afterDrill
--   For every player: counts the drill in the profile, fires
--   drill_survived for survivors, and adds a drill of wear to an upgraded
--   wrench (every 5 drills it needs a 20-coin repair at the shop). Offers
--   and the beacon repair are not here: OfferService listens to
--   RoundService.drillEnded, and CoopService watches the round phase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local DataService = require(script.Parent.DataService)
local GameEvents = require(script.Parent.GameEvents)
local UpgradeService = require(script.Parent.UpgradeService)
local Remotes = require(script.Parent.Remotes)
local MetricsFeed = require(script.Parent.MetricsFeed)

local DrillDirector = {}

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

function DrillDirector.beforeDrill(drill: number)
	workspace:SetAttribute("DrillNumber", drill)
	MetricsFeed.count("drills")
	for _, player in Players:GetPlayers() do
		local shields = UpgradeService.drillShields(player)
		local current = player:GetAttribute("ShieldCharges")
		if shields > 0 and (typeof(current) ~= "number" or current < shields) then
			player:SetAttribute("ShieldCharges", shields)
		end
	end
end

function DrillDirector.afterDrill()
	for _, player in Players:GetPlayers() do
		local data = DataService.tryGet(player)
		local humanoid = humanoidOf(player)
		local alive = humanoid ~= nil and humanoid.Health > 0
		if data ~= nil then
			data.drills += 1
			DataService.syncState(player)
			if alive then
				GameEvents.fire(player, "drill_survived")
				if UpgradeService.addWear(player) then
					Remotes.get("Feedback"):FireClient(
						player,
						"toast",
						string.format(
							"Your wrench is worn: repair it at the shop (%d coins)",
							Config.WRENCH_REPAIR_COST
						)
					)
				end
			end
		end
	end
end

return DrillDirector
