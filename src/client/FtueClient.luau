--!strict

-- The first five minutes (m16), the FTUE lesson's client half. The funnel
-- has five steps (Joined, FirstCoin, StartedDrill, SurvivedDrill,
-- FirstPurchase); the server saves the furthest one and logs each with
-- AnalyticsService's onboarding funnel. This module shows the one cue that
-- moves a new player to the next step, from FtueMachine.activeCue (the
-- ftue challenge, finished). It is driven by two server-set attributes on
-- the local player: OnboardingStep (Analytics, the saved step) and
-- FtueHintDelay (FtueService, the experiment's seconds):
--
--   1 Joined         pad_beam: a beam and an outline to the nearest coin pad
--   2 FirstCoin      beacon_beam: a beam and an outline to the beacon
--   3 StartedDrill   wrench_hint: "Press F", after FtueHintDelay seconds
--                    (cancelled at once if the player swings first)
--   4 SurvivedDrill  shop_highlight: an outline on the quartermaster
--   5 FirstPurchase  nothing
--
-- A returning player who finished onboarding, or who has played three
-- drills (the drills count comes from the Store), sees nothing
-- (FtueMachine.shouldSkip): teaching a veteran the pads again is noise.
-- The ftue_beam_hint experiment (the ftueVariant in the Store) keeps its
-- beacon_only arm: that arm skips the pad cue.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Accessibility = require(script.Parent.Accessibility)
local CombatClient = require(script.Parent.CombatClient)
local Store = require(script.Parent.Store)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FtueMachine = require(Shared:WaitForChild("FtueMachine"))
local UiScale = require(Shared:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}

-- The delay until the server's FtueHintDelay attribute arrives.
local DEFAULT_HINT_DELAY = 10
local TICK_SECONDS = 0.25
local CUE_COLOR = Color3.fromRGB(232, 184, 74)

local FtueClient = {}

FtueClient.TEXT = {
	pad_beam = "Walk onto a glowing coin pad",
	beacon_beam = "Go to the beacon and hold E to start the drill",
	wrench_hint = "Press F (or tap Swing) to hit the drone with your wrench",
	shop_highlight = "Spend your coins at the quartermaster",
	none = "",
} :: { [FtueMachine.CueKind]: string }

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function yard(): Instance?
	return workspace:FindFirstChild("Yard")
end

-- The part a cue points at, or nil (the wrench hint points at nothing).
local function targetFor(cue: FtueMachine.CueKind, from: Vector3?): BasePart?
	local folder = yard()
	if folder == nil then
		return nil
	end
	if cue == "pad_beam" then
		local pads = folder:FindFirstChild("CoinPads")
		local best: BasePart? = nil
		local bestDistance = math.huge
		local children: { Instance } = if pads then pads:GetChildren() else {}
		for _, pad in children do
			if pad:IsA("BasePart") then
				local distance = if from then (pad.Position - from).Magnitude else 0
				if distance < bestDistance then
					best, bestDistance = pad, distance
				end
			end
		end
		return best
	elseif cue == "beacon_beam" then
		local beacon = folder:FindFirstChild("Beacon")
		local pedestal = beacon and beacon:FindFirstChild("Pedestal")
		return if pedestal ~= nil and pedestal:IsA("BasePart") then pedestal else nil
	elseif cue == "shop_highlight" then
		local shop = folder:FindFirstChild("Shop")
		return if shop ~= nil and shop:IsA("BasePart") then shop else nil
	end
	return nil
end

function FtueClient.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconFtue"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 15
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0, 72)
	hint.Size = UDim2.fromOffset(0, 0)
	hint.AutomaticSize = Enum.AutomaticSize.XY
	hint.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	hint.BackgroundTransparency = 0.2
	hint.TextColor3 = Color3.fromRGB(245, 247, 250)
	hint.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	hint.Visible = false
	hint.Parent = screen
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = hint
	Accessibility.text(hint, 18)
	UiScale.attach(screen)
	screen.Parent = playerGui

	local highlight = Instance.new("Highlight")
	highlight.Name = "FtueHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineColor = CUE_COLOR
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Enabled = false
	highlight.Parent = screen

	local beam = Instance.new("Beam")
	beam.Name = "FtueBeam"
	beam.Color = ColorSequence.new(CUE_COLOR)
	beam.Width0 = 0.4
	beam.Width1 = 0.4
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new(0.35)
	beam.Enabled = false
	local fromAttachment = Instance.new("Attachment")
	fromAttachment.Name = "FtueFrom"
	local toAttachment = Instance.new("Attachment")
	toAttachment.Name = "FtueTo"
	beam.Attachment0 = fromAttachment
	beam.Attachment1 = toAttachment
	-- In Terrain, moved by WorldPosition each tick: parented to the
	-- character they would be destroyed with it on respawn
	-- (PlayerCharacterDestroyBehavior is Enabled).
	fromAttachment.Parent = workspace.Terrain
	toAttachment.Parent = workspace.Terrain
	beam.Parent = workspace.Terrain

	local function clear()
		hint.Visible = false
		highlight.Enabled = false
		highlight.Adornee = nil
		beam.Enabled = false
	end

	task.spawn(function()
		-- A swing while the step 3 hint waits cancels it for that step.
		local swung = false
		CombatClient.swung:Connect(function()
			swung = true
		end)
		local lastStep = -1
		local stepStartedAt = os.clock()
		while screen.Parent ~= nil do
			-- Until the server sets the step (after the profile loads) the
			-- attribute is nil, so a returning player never sees a cue.
			local attribute = player:GetAttribute("OnboardingStep")
			if typeof(attribute) ~= "number" then
				task.wait(TICK_SECONDS)
				continue
			end
			local step: number = attribute
			local drills = Store.get("drills")
			if FtueMachine.shouldSkip(step, if typeof(drills) == "number" then drills else nil) then
				clear()
				beam:Destroy()
				return
			end
			if step ~= lastStep then
				lastStep = step
				stepStartedAt = os.clock()
				swung = false
			end
			local delayAttribute = player:GetAttribute("FtueHintDelay")
			local hintDelay = if typeof(delayAttribute) == "number" then delayAttribute else DEFAULT_HINT_DELAY
			local cue: FtueMachine.CueKind = FtueMachine.activeCue(step, os.clock() - stepStartedAt, hintDelay)
			if cue == "wrench_hint" and swung then
				cue = "none"
			end
			-- The ftue_beam_hint experiment (m17): the beacon_only arm skips
			-- the pad cue and points at the beacon from the first second.
			local variant: string = Store.read("ftueVariant")
			if cue == "pad_beam" and variant == "beacon_only" then
				cue = "beacon_beam"
			end
			local root = rootOf(player)
			local target = targetFor(cue, if root then root.Position else nil)
			hint.Text = FtueClient.TEXT[cue] or ""
			hint.Visible = hint.Text ~= ""
			highlight.Adornee = target
			highlight.Enabled = target ~= nil
			if target ~= nil and root ~= nil then
				fromAttachment.WorldPosition = root.Position
				toAttachment.WorldPosition = target.Position
				beam.Enabled = cue ~= "shop_highlight"
			else
				beam.Enabled = false
			end
			task.wait(TICK_SECONDS)
		end
	end)
end

return FtueClient
