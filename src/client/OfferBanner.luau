--!strict

-- Shows a contextual offer from OfferService (m16): one line of plain copy
-- and two equal buttons, Open shop and Close. No timer, no flashing, and
-- the close button is as easy to hit as the other. The banner never
-- buys anything: Open shop opens the shop panel (ShopGui.requestOpen),
-- where the player sees every price and the normal ShopBuy request
-- applies. The server sends the offer kind (and the Shield's coin price);
-- this banner builds the line. The Coin Pack's Robux price is read here
-- with MarketplaceService, so the player sees their regional price. The banner closes itself after a while if ignored. The server
-- only sends an offer after a drill, so it never shows during one.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local ShopGui = require(script.Parent.ShopGui)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiScale = require(Shared:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}
local OfferRules = require(Shared:WaitForChild("OfferRules"))
local ShopLabels = require(Shared:WaitForChild("ShopLabels"))
local idsModule = Shared:WaitForChild("Ids")
if not idsModule:IsA("ModuleScript") then
	error("Shared.Ids is not a ModuleScript")
end
local Ids = require(idsModule) :: {
	COIN_PACK_PRODUCT_ID: number,
}

local CLOSE_AFTER_SECONDS = 12

local OfferBanner = {}

local function remote(name: string): RemoteEvent
	local found = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
	if not found:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return found
end

-- The Coin Pack's PriceInRobux for this player, asked once. nil when the
-- lookup failed (the banner then says Robux, like the shop).
local packPrice: number? = nil
local packPriceAsked = false

local function coinPackPrice(): number?
	if packPriceAsked then
		return packPrice
	end
	packPriceAsked = true
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(Ids.COIN_PACK_PRODUCT_ID, Enum.InfoType.Product)
	end)
	if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
		packPrice = info.PriceInRobux
	end
	return packPrice
end

-- The banner line for an offer, or nil when there is nothing to show. The
-- Coin Pack lookup can yield, the Shield line never does.
function OfferBanner.copyFor(kind: unknown, price: unknown): string?
	if kind == "shield" and typeof(price) == "number" then
		return OfferRules.copy("shield", price)
	elseif kind == "coin-pack" and Ids.COIN_PACK_PRODUCT_ID > 0 then
		local robux = coinPackPrice()
		if robux ~= nil then
			return OfferRules.copy("coin-pack", robux)
		end
		return string.format("Coin Pack, %d coins: %s", OfferRules.COIN_PACK_COINS, ShopLabels.robux(nil))
	end
	return nil
end

local function makeButton(parent: Instance, name: string, text: string, color: Color3): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.Size = UDim2.new(0.5, -6, 0, 40)
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	item.TextColor3 = Color3.fromRGB(245, 247, 250)
	item.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	item.Text = text
	item.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = item
	Accessibility.text(item, 17)
	return item
end

function OfferBanner.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconOffer"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 35

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -210)
	panel.Size = UDim2.fromOffset(380, 110)
	panel.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	panel.BackgroundTransparency = 0.1
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local text = Instance.new("TextLabel")
	text.Name = "Copy"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(12, 10)
	text.Size = UDim2.new(1, -24, 0, 40)
	text.TextWrapped = true
	text.TextColor3 = Color3.fromRGB(245, 247, 250)
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	text.Parent = panel
	Accessibility.text(text, 18)

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.BackgroundTransparency = 1
	row.Position = UDim2.new(0, 12, 1, -52)
	row.Size = UDim2.new(1, -24, 0, 40)
	row.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 12)
	layout.Parent = row
	local openShop = makeButton(row, "OpenShop", "Open shop", Color3.fromRGB(28, 122, 78))
	local close = makeButton(row, "Close", "Close", Color3.fromRGB(48, 52, 60))

	UiScale.attach(screen)
	screen.Parent = player:WaitForChild("PlayerGui")

	local shownAt = 0

	local function hide()
		panel.Visible = false
		if GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(panel) then
			GuiService.SelectedObject = nil
		end
	end

	openShop.Activated:Connect(function()
		hide()
		ShopGui.requestOpen()
	end)
	close.Activated:Connect(hide)

	remote("Offer").OnClientEvent:Connect(function(kind: unknown, price: unknown)
		-- The price lookup can yield, so this runs on its own thread.
		local copy = OfferBanner.copyFor(kind, price)
		if copy == nil then
			return
		end
		text.Text = copy
		panel.Visible = true
		local at = os.clock()
		shownAt = at
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = close
		end
		task.delay(CLOSE_AFTER_SECONDS, function()
			if shownAt == at then
				hide()
			end
		end)
	end)
end

return OfferBanner
