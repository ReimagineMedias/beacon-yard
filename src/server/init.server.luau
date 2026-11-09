--!strict

-- Rojo turns this folder into one Script, and each sibling file into a
-- child ModuleScript. Require those children with require(script.X); a
-- path like script.Parent would point at ServerScriptService instead.
-- This script is the only boot path. It starts services in order, and
-- it does not do gameplay itself.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(script.Remotes)
local MapBuilder = require(script.MapBuilder)
local DataService = require(script.DataService)
local CoinService = require(script.CoinService)
local ShopService = require(script.ShopService)
local CombatService = require(script.CombatService)
local DroneService = require(script.DroneService)
local CrawlerService = require(script.CrawlerService)
local RoundService = require(script.RoundService)
local ExhibitService = require(script.ExhibitService)
local WorldLook = require(script.WorldLook)
local TeamService = require(script.TeamService)
local AnnounceService = require(script.AnnounceService)
local PolicyProbe = require(script.PolicyProbe)
local MonetizationService = require(script.MonetizationService)
local SettingsService = require(script.SettingsService)

Remotes.init()
SettingsService.start()
WorldLook.start()
-- The wrench has to exist before the first character spawns. MapBuilder
-- and DataService can yield, and StarterPack only copies tools at spawn.
CombatService.start()
local map = MapBuilder.build()
DataService.start()
MonetizationService.start()
CoinService.start(map.pads)
ShopService.start(map.shopPrompt)
local drone = DroneService.start(map.droneSpawn)
local crawler = CrawlerService.start({ spawn = map.crawlerSpawn, container = map.yard })
RoundService.start({
	prompt = map.beaconPrompt,
	gateLeft = map.gateLeft,
	gateRight = map.gateRight,
	-- Both enemies switch on and off with the drill.
	setDroneActive = function(on: boolean)
		drone.setActive(on)
		crawler.setActive(on)
	end,
})
ExhibitService.start(map.yard)
TeamService.start()
AnnounceService.start()
PolicyProbe.start()

-- The Studio command bar has its own require cache, so a test that
-- requires these services from the command bar would get a second,
-- empty copy. Requiring the suite here binds it to this script's cache.
-- Invoke ServerScriptService.RunGameTests from the command bar to run it.
local testModule = ReplicatedStorage:FindFirstChild("GameTests")
if testModule and testModule:IsA("ModuleScript") then
	local runTests = require(testModule) :: () -> ()
	local runner = Instance.new("BindableFunction")
	runner.Name = "RunGameTests"
	runner.Parent = ServerScriptService
	function runner.OnInvoke(): string
		runTests()
		return "ran"
	end
end
