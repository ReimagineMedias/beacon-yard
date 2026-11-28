--!strict

-- The timed hint of the first-session cues (m16, the FTUE lesson). The
-- wrench hint on onboarding step 3 waits a number of seconds, and that
-- number is an experiment: the Experience Config key ftue_hint_delay, read
-- per player, so each player is enrolled in the arm they see. This service
-- puts the number, clamped to 3 to 30 seconds with 10 as the default, in
-- the FtueHintDelay player attribute. FtueClient reads it together with
-- the OnboardingStep attribute (Analytics sets that one).
--
-- ConfigService:GetConfigForPlayerAsync gives the player's own snapshot
-- (it applies the experiments running for that player and enrols them).
-- It is server-only and can throw, so it runs in a pcall. Until the
-- snapshot arrives, or when Experience Configs are unavailable, the
-- attribute holds the default.
--
-- A player who skips the guide (FtueMachine.shouldSkip with the profile's
-- drills: finished, or three drills played) needs no hint delay, so the
-- service never asks ConfigService for them, which also keeps them out of
-- the experiment. FtueClient makes the same call and shows them no cues.

local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FtueMachine = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FtueMachine"))

local DataService = require(script.Parent.DataService)

local KEY = "ftue_hint_delay"
local MIN_DELAY = 3
local MAX_DELAY = 30
local DEFAULT_DELAY = 10

local FtueService = {}
FtueService.deps = { "DataService" }

local started = false

-- Pure: turns the raw config value into seconds. Anything that is not a
-- real number is the default; a number is clamped to 3..30.
function FtueService.clampDelay(raw: unknown): number
	if typeof(raw) == "number" and raw == raw then
		return math.clamp(raw, MIN_DELAY, MAX_DELAY)
	end
	return DEFAULT_DELAY
end

local function apply(player: Player)
	player:SetAttribute("FtueHintDelay", DEFAULT_DELAY)
	-- The snapshot loads after the join; the default stands until then.
	task.spawn(function()
		local data = DataService.tryGet(player)
		if data ~= nil and FtueMachine.shouldSkip(data.onboardingStep, data.drills) then
			return
		end
		-- One read of one key per player snapshot, so an unset key makes the
		-- engine warn at most once per player.
		local ok, snapshot = pcall(function()
			return ConfigService:GetConfigForPlayerAsync(player)
		end)
		if ok and player.Parent == Players then
			player:SetAttribute("FtueHintDelay", FtueService.clampDelay((snapshot :: ConfigSnapshot):GetValue(KEY)))
		end
	end)
end

function FtueService.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(apply)
	for _, player in Players:GetPlayers() do
		apply(player)
	end
end

return FtueService
