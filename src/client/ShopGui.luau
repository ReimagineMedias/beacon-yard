--!strict

-- A shop button is a request, not a purchase. This GUI stays hidden
-- until ShopOpen arrives for this player. The buttons show the shared
-- config prices and fire ShopBuy with Speed or Shield. The server
-- spends the coins or sends a deny. Closing the panel is local. Until
-- COIN_PACK_PRODUCT_ID is set in Ids.luau, the Coin Pack button says so.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiScale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local typesModule = sharedFolder:WaitForChild("Types")
if not typesModule:IsA("ModuleScript") then
	error("Shared.Types is not a ModuleScript")
end
local Types = require(typesModule)

type ShopItem = Types.ShopItem

local idsModule = sharedFolder:WaitForChild("Ids")
if not idsModule:IsA("ModuleScript") then
	error("Shared.Ids is not a ModuleScript")
end
local Ids = require(idsModule) :: {
	COIN_PACK_PRODUCT_ID: number,
}

type PriceConfig = {
	SPEED_PRICE: number,
	SHIELD_PRICE: number,
	COIN_PACK_COINS: number,
}

local ShopGui = {}

local function boldFont(): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
end

local function remoteEvent(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local child = folder:WaitForChild(name)
	if not child:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return child
end

local function loadPrices(): PriceConfig
	local moduleScript = sharedFolder:WaitForChild("Config")
	if not moduleScript:IsA("ModuleScript") then
		error("Shared.Config is not a ModuleScript")
	end
	local loaded = require(moduleScript) :: PriceConfig
	if
		typeof(loaded.SPEED_PRICE) ~= "number"
		or typeof(loaded.SHIELD_PRICE) ~= "number"
		or typeof(loaded.COIN_PACK_COINS) ~= "number"
	then
		error("Shared.Config is missing a shop price")
	end
	return loaded
end

local function corner(parent: Instance, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

function ShopGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("ShopGui must run on the client")
	end

	local prices = loadPrices()
	local shopOpen = remoteEvent("ShopOpen")
	local shopBuy = remoteEvent("ShopBuy")
	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconShop"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 20
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.IgnoreGuiInset = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(400, 480)
	panel.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = screen
	corner(panel, 12)

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Color3.fromRGB(232, 184, 74)
	panelStroke.Thickness = 1.5
	panelStroke.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 18)
	padding.PaddingBottom = UDim.new(0, 18)
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 18)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 12)
	layout.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.BorderSizePixel = 0
	title.Size = UDim2.new(1, 0, 0, 40)
	title.FontFace = boldFont()
	title.TextSize = 28
	title.TextColor3 = Color3.fromRGB(245, 247, 250)
	title.Text = "Quartermaster"
	title.LayoutOrder = 1
	title.Parent = panel

	local function buyButton(name: ShopItem, price: number, color: Color3, order: number): TextButton
		local button = Instance.new("TextButton")
		button.Name = name
		button.Size = UDim2.new(1, 0, 0, 84)
		button.BackgroundColor3 = color
		button.BackgroundTransparency = 0
		button.BorderSizePixel = 0
		button.AutoButtonColor = true
		button.FontFace = boldFont()
		button.TextSize = 26
		button.TextColor3 = Color3.fromRGB(255, 255, 255)
		button.Text = string.format("%s\n%d coins", name, price)
		button.LayoutOrder = order
		button.Parent = panel
		corner(button, 10)
		button.Activated:Connect(function()
			shopBuy:FireServer(name)
		end)
		return button
	end

	buyButton("Speed", prices.SPEED_PRICE, Color3.fromRGB(28, 122, 78), 2)
	buyButton("Shield", prices.SHIELD_PRICE, Color3.fromRGB(36, 92, 168), 3)

	local packReady = Ids.COIN_PACK_PRODUCT_ID > 0
	local pack = Instance.new("TextButton")
	pack.Name = "CoinPack"
	pack.Size = UDim2.new(1, 0, 0, 84)
	pack.BackgroundColor3 = if packReady then Color3.fromRGB(168, 112, 28) else Color3.fromRGB(48, 52, 60)
	pack.BorderSizePixel = 0
	pack.AutoButtonColor = true
	pack.FontFace = boldFont()
	pack.TextSize = 26
	pack.TextColor3 = Color3.fromRGB(255, 255, 255)
	pack.TextWrapped = true
	pack.Text = if packReady
		then string.format("Coin Pack\n%d coins", prices.COIN_PACK_COINS)
		else "Coin Pack\nset COIN_PACK_PRODUCT_ID"
	pack.LayoutOrder = 4
	pack.Parent = panel
	corner(pack, 10)
	pack.Activated:Connect(function()
		shopBuy:FireServer("CoinPack")
	end)

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Size = UDim2.new(1, 0, 0, 44)
	close.BackgroundColor3 = Color3.fromRGB(48, 52, 60)
	close.BorderSizePixel = 0
	close.AutoButtonColor = true
	close.FontFace = boldFont()
	close.TextSize = 20
	close.TextColor3 = Color3.fromRGB(245, 247, 250)
	close.Text = "Close"
	close.LayoutOrder = 5
	close.Parent = panel
	corner(close, 8)
	close.Activated:Connect(function()
		panel.Visible = false
	end)

	UiScale.attach(screen)
	screen.Parent = playerGui

	shopOpen.OnClientEvent:Connect(function()
		panel.Visible = true
	end)
end

return ShopGui
