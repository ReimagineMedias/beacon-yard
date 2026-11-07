--!strict

-- AnalyticsService records what players did, for the Creator Hub, not
-- for gameplay. LogCustomEvent can throw in an unpublished place, the
-- same way DataStores do. A failure is logged once and the yard keeps
-- running. The event names are the course hook: round_started,
-- coin_collected, and item_bought.

local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

local warned = false

function Analytics.log(player: Player, eventName: string, value: number?)
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value)
	end)
	if ok or warned then
		return
	end
	warned = true
	warn("AnalyticsService is unavailable (" .. tostring(err) .. "). Custom events were skipped.")
end

return Analytics
