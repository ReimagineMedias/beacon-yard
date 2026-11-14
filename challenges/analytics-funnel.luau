--!strict

-- Starts from m12-money.
-- Level 3 for the analytics chapter: a new onboarding step, OpenedShop,
-- between SurvivedDrill and FirstPurchase, logged when the quartermaster
-- prompt opens the shop. Run it from a bindable in the server script's
-- require cache (see the challenges README), because it calls the live
-- Analytics module and your profile. Not part of the default suite.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local NAME = "analytics_opened_shop"

type AnalyticsApi = {
	onboarding: (player: Player, step: string) -> boolean,
	onboardingIndex: (step: string) -> number,
}
type DataApi = {
	get: (player: Player) -> { onboardingStep: number },
}

local function pass(name: string)
	print("TEST PASS " .. name)
end

local function fail(name: string, reason: string)
	print("TEST FAIL " .. name .. ": " .. reason)
end

local function serverModule(name: string): ModuleScript?
	local server = ServerScriptService:FindFirstChild("Server")
	local child = server and server:FindFirstChild(name)
	if child ~= nil and child:IsA("ModuleScript") then
		return child
	end
	return nil
end

local function run(_ctx: unknown)
	local analyticsModule = serverModule("Analytics")
	local dataModule = serverModule("DataService")
	local player = Players:GetPlayers()[1]
	if analyticsModule == nil or dataModule == nil or player == nil then
		fail(NAME, "Analytics, DataService or a player is missing")
		return
	end
	local Analytics = require(analyticsModule) :: AnalyticsApi
	local DataService = require(dataModule) :: DataApi

	local survived = Analytics.onboardingIndex("SurvivedDrill")
	local opened = Analytics.onboardingIndex("OpenedShop")
	local purchase = Analytics.onboardingIndex("FirstPurchase")
	if not (survived == 4 and opened == 5 and purchase == 6) then
		fail(NAME, string.format("indexes SurvivedDrill=%d OpenedShop=%d FirstPurchase=%d", survived, opened, purchase))
		return
	end

	local data = DataService.get(player)
	local saved = data.onboardingStep
	data.onboardingStep = survived
	local logged = Analytics.onboarding(player, "OpenedShop")
	local stepAfter = data.onboardingStep
	data.onboardingStep = math.max(saved, stepAfter)
	if logged and stepAfter == 5 then
		pass(NAME)
	else
		fail(NAME, string.format("logged=%s step=%d", tostring(logged), stepAfter))
	end
end

return {
	name = "analytics-funnel",
	milestone = "m12-money",
	run = run,
}
