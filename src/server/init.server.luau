--!strict

-- Rojo turns this folder into one Script, and each sibling file into a
-- child ModuleScript. Require those children with require(script.X); a
-- path like script.Parent would point at ServerScriptService instead.
-- This script is the only boot path. It starts the services in order
-- and does no gameplay itself.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(script.Remotes)
local DataService = require(script.DataService)
local CoinService = require(script.CoinService)
local RoundService = require(script.RoundService)

local yard = workspace:WaitForChild("Yard")

local function part(parent: Instance, name: string): BasePart
	local child = parent:WaitForChild(name)
	if not child:IsA("BasePart") then
		error(child:GetFullName() .. " must be a part")
	end
	return child
end

local function coinPads(): { BasePart }
	local folder = yard:WaitForChild("CoinPads")
	local pads: { BasePart } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(pads, child)
		end
	end
	return pads
end

Remotes.init()
DataService.start()
CoinService.start(coinPads())

local beaconPrompt = part(yard:WaitForChild("Beacon"), "Pedestal"):FindFirstChildOfClass("ProximityPrompt")
if beaconPrompt == nil then
	error("The beacon pedestal needs a ProximityPrompt")
end
RoundService.start({
	prompt = beaconPrompt,
	gateLeft = part(yard, "GateLeft"),
	gateRight = part(yard, "GateRight"),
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
