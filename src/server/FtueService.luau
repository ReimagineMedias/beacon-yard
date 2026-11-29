--!strict

-- The timed hint of the first-session cues (m16, the FTUE lesson). The
-- wrench hint on onboarding step 3 waits a number of seconds, and that
-- number is an experiment: the Experience Config key ftue_hint_delay, read
-- per player, so each player is enrolled in the arm they see. This service
-- puts the number, clamped to 3 to 30 seconds with 10 as the default, in
-- the FtueHintDelay player attribute. FtueClient reads it together with
-- the OnboardingStep attribute (Analytics sets that one).
--
-- FlagService already loads each player's own ConfigService snapshot
-- (GetConfigForPlayerAsync, in a pcall), so this reads it from there and
-- never calls ConfigService itself. Until that snapshot arrives, or when
-- Experience Configs are unavailable, the attribute holds the default.

local Players = game:GetService("Players")

local FlagService = require(script.Parent.FlagService)

local FtueService = {}
FtueService.deps = { "FlagService" }

local started = false

-- The delay for a player now, in seconds (LiveFlags clamps it to 3..30).
function FtueService.delayFor(player: Player): number
	return FlagService.valueFor(player, "ftue_hint_delay") :: number
end

local function apply(player: Player)
	player:SetAttribute("FtueHintDelay", FtueService.delayFor(player))
end

function FtueService.start()
	if started then
		return
	end
	started = true
	-- The snapshot loads after the join; the default stands until then.
	FlagService.variantLoaded:Connect(function(player: Player)
		apply(player)
	end)
	Players.PlayerAdded:Connect(apply)
	for _, player in Players:GetPlayers() do
		apply(player)
	end
end

return FtueService
