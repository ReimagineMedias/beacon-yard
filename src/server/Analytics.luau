--!strict

-- AnalyticsService records what players did, for the Creator Hub, not
-- for gameplay. It takes three kinds of event here:
--
--   Custom events (log): one name and a number, such as round_started,
--   plus up to three string fields that split the chart (customFields).
--   Roblox honours only CustomField01 to 03 and keeps at most 8,000
--   distinct field combinations per experience, so a field holds a small
--   fixed set of words (an outcome, a quest id, "Wave 3"), never a user
--   id or a timestamp. One event name with a field beats one name per
--   variant.
--   The onboarding funnel (onboarding): the first-session steps in order,
--   Joined > FirstCoin > StartedDrill > SurvivedDrill > FirstPurchase.
--   The Funnels page shows where new players stop. The saved step is also
--   mirrored to the OnboardingStep player attribute, on join and on every
--   advance, for the client's FTUE cues.
--   Economy events (coinSource, coinSink): every coin that enters or
--   leaves the game, with the balance after it. The Economy page shows
--   where coins come from and where they go.
--
-- Events are sent only from the server and only in a published game. A
-- call that throws is logged once and the yard keeps running.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnalyticsFields = require(Shared:WaitForChild("AnalyticsFields"))

local DataService = require(script.Parent.DataService)
local PlayerState = require(script.Parent.PlayerState)
local MetricsFeed = require(script.Parent.MetricsFeed)
local EconomyAudit = require(script.Parent.EconomyAudit)

export type OnboardingStep = "Joined" | "FirstCoin" | "StartedDrill" | "SurvivedDrill" | "FirstPurchase"

-- The order is the funnel. Step numbers are positions in this list.
local ONBOARDING: { OnboardingStep } = { "Joined", "FirstCoin", "StartedDrill", "SurvivedDrill", "FirstPurchase" }

local CURRENCY = "Coins"

local Analytics = {}
Analytics.deps = { "DataService", "MetricsFeed", "PlayerState" }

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

-- Turns up to three strings into the dictionary LogCustomEvent wants (see
-- AnalyticsFields). Nil when there is nothing to send.
function Analytics.customFields(fields: { string }?): { [string]: string }?
	return AnalyticsFields.build(fields)
end

function Analytics.log(player: Player, eventName: string, value: number?, fields: { string }?)
	local custom = Analytics.customFields(fields)
	safely(function()
		AnalyticsService:LogCustomEvent(player, eventName, value, custom)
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
	-- The client's FTUE cues (m16) read the step from the OnboardingStep
	-- attribute; PlayerState carries the same number for the rest of the UI.
	player:SetAttribute("OnboardingStep", index)
	PlayerState.set(player, "onboardingStep", index)
	safely(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, index, step)
	end)
	return true
end

-- Coins entering the game. transactionType is an
-- Enum.AnalyticsEconomyTransactionType name, such as "Gameplay" or "IAP".
-- sku names what paid out, such as "CoinPickup".
function Analytics.coinSource(player: Player, amount: number, balance: number, transactionType: string, sku: string)
	MetricsFeed.count("coinsEarned", amount)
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
	MetricsFeed.count("coinsSpent", amount)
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
			-- A returning player keeps their saved step; Joined only logs
			-- for a new one, so the attribute is set first.
			local ok, data = pcall(DataService.get, player)
			if ok then
				player:SetAttribute("OnboardingStep", data.onboardingStep)
			end
			Analytics.onboarding(player, "Joined")
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	-- A repair applied from the patch store (ProfilePatches): the value is
	-- the coin change, the field the short reason the operator gave.
	DataService.patchApplied:Connect(function(player: Player, reason: string, coins: number)
		Analytics.log(player, "profile_patch_applied", coins, { reason })
	end)
end

return Analytics
