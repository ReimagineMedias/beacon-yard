--!strict

-- Rojo turns this folder into one Script, and each sibling file into a
-- child ModuleScript. Require those children with require(script.X); a
-- path like script.Parent would point at ServerScriptService instead.
-- This script is the only boot path. It starts services in order, and
-- it does not do gameplay itself. From m11 the same script boots either
-- place of the experience: PlaceRole says whether this server is the
-- Lobby, a Match, or Solo (one place, the way the game ran before).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlaceRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlaceRole")) :: {
	current: () -> string,
	configured: () -> boolean,
}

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
local PassService = require(script.PassService)
local BadgeAwards = require(script.BadgeAwards)
local Analytics = require(script.Analytics)
local FlagService = require(script.FlagService)
local LobbyBuilder = require(script.LobbyBuilder)
local QueueService = require(script.QueueService)
local LeaderboardService = require(script.LeaderboardService)
local MatchService = require(script.MatchService)

local role = PlaceRole.current()
if role == "Solo" and not PlaceRole.configured() then
	warn("[Ids] PLACE_ID or YARD_PLACE_ID is 0, so this runs as one place: the yard, with no lobby or queue.")
end

Remotes.init()
SettingsService.start()
WorldLook.start()

if role == "Lobby" then
	-- The lobby keeps the profile (coins show in the HUD and travel with
	-- the player) and runs the queue and the board. It has no yard, no
	-- wrench and no enemies.
	DataService.start()
	PassService.start()
	Analytics.start()
	local lobby = LobbyBuilder.build()
	QueueService.start(lobby.queuePrompt)
	LeaderboardService.start(lobby.board)
else
	-- The wrench has to exist before the first character spawns. MapBuilder
	-- and DataService can yield, and StarterPack only copies tools at spawn.
	CombatService.start()
	local map = MapBuilder.build()
	DataService.start()
	MonetizationService.start()
	PassService.start()
	BadgeAwards.start()
	Analytics.start()
	FlagService.start()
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
	if role == "Match" then
		-- A match starts itself once the group has arrived, and ends by
		-- sending everyone back to the lobby.
		MatchService.start({
			requestStart = function(player: Player)
				RoundService.requestStart(player)
			end,
		})
	end
end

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
	function runner.OnInvoke(testName: string?, challengeId: string?): string
		if testName ~= nil then
			local runChallenge = require(testModule:WaitForChild("RunChallenge"))
			return if runChallenge(testName, challengeId) then "passed" else "failed"
		end
		runTests()
		return "ran"
	end
end
