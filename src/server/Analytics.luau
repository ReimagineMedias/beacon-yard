--!strict

-- AnalyticsService records what players did, for the Creator Hub, not
-- for gameplay. It takes three kinds of event here:
--
--   Custom events (log): one name and a number, such as round_started.
--   The onboarding funnel (onboarding): the first-session steps in order,
--   Joined > FirstCoin > StartedDrill > SurvivedDrill > FirstPurchase.
--   The Funnels page shows where new players stop.
--   Economy events (coinSource, coinSink): every coin that enters or
--   leaves the game, with the balance after it. The Economy page shows
--   where coins come from and where they go.
--
-- Events are sent only from the server and only in a published game. A
-- call that throws is logged once and the yard keeps running.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local DataService = require(script.Parent.DataService)
local EconomyAudit = require(script.Parent.EconomyAudit)

export type OnboardingStep = "Joined" | "FirstCoin" | "StartedDrill" | "SurvivedDrill" | "FirstPurchase"

-- The order is the funnel. Step numbers are positions in this list.
local ONBOARDING: { OnboardingStep } = { "Joined", "FirstCoin", "StartedDrill", "SurvivedDrill", "FirstPurchase" }

local CURRENCY = "Coins"

local Analytics = {}
Analytics.deps = { "DataService" }

local warned = false

local function safely(call: () -> ())
	local failure = ""
	-- xpcall, not pcall: a function that returns nothing gives pcall no
	-- second value to read the error from.
	local ok = xpcall(call, function(message: unknown)
		failure = tostring(message)
	end)
	if ok or warned then
		return
	end
	warned = true
	warn("AnalyticsService is unavailable (" .. failure .. "). Analytics events were skipped.")
end

function Analytics.log(player: Player, eventName: string, value: number?)
	safely(function()
		AnalyticsService:LogCustomEvent(player, eventName, value)
	end)
end

function Analytics.onboardingIndex(step: OnboardingStep): number
	return table.find(ONBOARDING, step) or 0
end

-- Logs a funnel step the first time this player reaches it. The furthest
-- step is saved in the profile, so a returning player does not log
-- Joined again, and an earlier step reached late is not logged at all.
-- Returns true when the step was logged now.
function Analytics.onboarding(player: Player, step: OnboardingStep): boolean
	local index = Analytics.onboardingIndex(step)
	local ok, data = pcall(DataService.get, player)
	if not ok or index <= data.onboardingStep then
		return false
	end
	data.onboardingStep = index
	safely(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, index, step)
	end)
	return true
end

-- Coins entering the game. transactionType is an
-- Enum.AnalyticsEconomyTransactionType name, such as "Gameplay" or "IAP".
-- sku names what paid out, such as "CoinPickup".
function Analytics.coinSource(player: Player, amount: number, balance: number, transactionType: string, sku: string)
	-- Large grants get an audit record (EconomyAudit).
	EconomyAudit.record(player, amount, balance, sku, Analytics.log)
	safely(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			CURRENCY,
			amount,
			balance,
			transactionType,
			sku
		)
	end)
end

-- Coins leaving the game. The amount is positive; the dashboard shows
-- sinks as negative by itself.
function Analytics.coinSink(player: Player, amount: number, balance: number, transactionType: string, sku: string)
	safely(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			CURRENCY,
			amount,
			balance,
			transactionType,
			sku
		)
	end)
end

-- Joined is logged once the profile has loaded, which is when
-- DataService creates leaderstats.
function Analytics.start()
	local function joined(player: Player)
		if player:WaitForChild("leaderstats", 30) ~= nil then
			Analytics.onboarding(player, "Joined")
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
end

return Analytics
