--!strict

-- Rojo turns this folder into one Script, and each sibling file into a
-- child ModuleScript. Require those children with require(script.X); a
-- path like script.Parent would point at ServerScriptService instead.
-- This script is the only boot path. It starts the services in order
-- and does no gameplay itself.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(script.Remotes)
local MapBuilder = require(script.MapBuilder)
local DataService = require(script.DataService)
local CoinService = require(script.CoinService)
local RoundService = require(script.RoundService)
local WorldLook = require(script.WorldLook)

Remotes.init()
WorldLook.start()
local map = MapBuilder.build()
DataService.start()
CoinService.start(map.pads)
RoundService.start({
	prompt = map.beaconPrompt,
	gateLeft = map.gateLeft,
	gateRight = map.gateRight,
})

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
