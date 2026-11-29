--!strict

-- The season banner (m17): while a beat of the live season runs, a strip
-- at the top says what it is, what it pays and how long it has left, so a
-- player who joins mid-weekend knows why coins pay double. It reads the
-- season from the Store (PlayerState), which SeasonService sets; nothing
-- here decides anything. The countdown uses the server clock.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Accessibility = require(script.Parent.Accessibility)
local Store = require(script.Parent.Store)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local UiScale = require(Shared:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}

local SeasonBanner = {}

-- "2d 4h", "3h 12m" or "8m": the two largest units, never seconds.
function SeasonBanner.timeLeft(seconds: number): string
	local total = math.max(0, math.floor(seconds / 60))
	local days = math.floor(total / 1440)
	local hours = math.floor(total % 1440 / 60)
	local minutes = total % 60
	if days > 0 then
		return string.format("%dd %dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %dm", hours, minutes)
	end
	return string.format("%dm", minutes)
end

-- The banner text for a season view at server time `now`, or "" for none.
function SeasonBanner.text(season: Types.SeasonView, now: number): string
	if season.id == "" then
		return ""
	end
	local pays = if season.kind == "repair_week" then "beacon repairs pay" else "pickups pay"
	return string.format(
		"%s: %s x%g, %s left",
		season.label,
		pays,
		season.multiplier,
		SeasonBanner.timeLeft(season.endsAt - now)
	)
end

function SeasonBanner.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconSeason"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 12
	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 36)
	banner.Size = UDim2.fromOffset(0, 0)
	banner.AutomaticSize = Enum.AutomaticSize.XY
	banner.BackgroundColor3 = Color3.fromRGB(120, 72, 22)
	banner.BackgroundTransparency = 0.15
	banner.TextColor3 = Color3.fromRGB(255, 236, 196)
	banner.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	banner.Visible = false
	banner.Parent = screen
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = banner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = banner
	Accessibility.text(banner, 16)
	UiScale.attach(screen)
	screen.Parent = player:WaitForChild("PlayerGui")

	task.spawn(function()
		while screen.Parent ~= nil do
			local season: Types.SeasonView = Store.read("season")
			local text = SeasonBanner.text(season, workspace:GetServerTimeNow())
			banner.Text = text
			banner.Visible = text ~= ""
			task.wait(1)
		end
	end)
end

return SeasonBanner
