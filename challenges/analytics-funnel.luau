--!strict

-- Starts from m12-money.
-- Level 3 for the analytics chapter: a new onboarding step, OpenedShop,
-- between SurvivedDrill and FirstPurchase, logged when the quartermaster
-- prompt opens the shop. Run it with RunGameTests:Invoke("analytics-funnel", "analytics-opened-shop")
-- (see the challenges README), because it calls the live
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

local function serverModule(name: string): ModuleScript?
	local server = ServerScriptService:FindFirstChild("Server")
	local child = server and server:FindFirstChild(name)
	if child ~= nil and child:IsA("ModuleScript") then
		return child
	end
	return nil
end

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local analyticsModule = serverModule("Analytics")
	local dataModule = serverModule("DataService")
	local player = Players:GetPlayers()[1]
	if analyticsModule == nil or dataModule == nil or player == nil then
		expect(NAME, false, "Analytics, DataService or a player is missing")
		return
	end
	local Analytics = require(analyticsModule) :: AnalyticsApi
	local DataService = require(dataModule) :: DataApi

	local survived = Analytics.onboardingIndex("SurvivedDrill")
	local opened = Analytics.onboardingIndex("OpenedShop")
	local purchase = Analytics.onboardingIndex("FirstPurchase")
	if not (survived == 4 and opened == 5 and purchase == 6) then
		expect(
			NAME,
			false,
			string.format("indexes SurvivedDrill=%d OpenedShop=%d FirstPurchase=%d", survived, opened, purchase)
		)
		return
	end

	local data = DataService.get(player)
	local saved = data.onboardingStep
	data.onboardingStep = survived
	local logged = Analytics.onboarding(player, "OpenedShop")
	local stepAfter = data.onboardingStep
	data.onboardingStep = math.max(saved, stepAfter)
	if logged and stepAfter == 5 then
		expect(NAME, true, "")
	else
		expect(NAME, false, string.format("logged=%s step=%d", tostring(logged), stepAfter))
	end
end

return {
	name = "analytics-funnel",
	milestone = "m12-money",
	run = run,
}
