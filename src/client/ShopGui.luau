--!strict

-- A shop button is a request, not a purchase. This GUI stays hidden
-- until ShopOpen arrives for this player. The buttons show the shared
-- config prices and fire ShopBuy with Speed or Shield. The server
-- spends the coins or sends a deny. Closing the panel is local. Until
-- COIN_PACK_PRODUCT_ID is set in Ids.luau, the Coin Pack button says so.
--
-- The polish is all local too. The panel pops in with a short tween
-- (skipped with reduced motion), shows your coins, and dims an item you
-- cannot afford yet. On a gamepad the first button is selected when the
-- panel opens and B closes it: CloseShop is bound only while the panel
-- is open, so B goes back to Roblox the moment it closes.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local Controls = require(script.Parent.Controls)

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

type ShopConfig = {
	SPEED_PRICE: number,
	SHIELD_PRICE: number,
	COIN_PACK_COINS: number,
	UI_TWEEN_SECONDS: number,
}

type CoinItem = {
	button: TextButton,
	price: number,
	label: string,
	detail: string,
}

local GOLD = Color3.fromRGB(232, 184, 74)
local INK = Color3.fromRGB(245, 247, 250)
local SLATE = Color3.fromRGB(48, 52, 60)
local CLOSED_SCALE = 0.92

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

local function loadConfig(): ShopConfig
	local moduleScript = sharedFolder:WaitForChild("Config")
	if not moduleScript:IsA("ModuleScript") then
		error("Shared.Config is not a ModuleScript")
	end
	local loaded = require(moduleScript) :: ShopConfig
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

-- A thin gold outline that shows while the mouse is over the button or a
-- gamepad has it selected.
local function focusRing(button: TextButton)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Focus"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = GOLD
	stroke.Thickness = 2
	stroke.Enabled = false
	stroke.Parent = button
	local function show(on: boolean)
		stroke.Enabled = on
	end
	button.MouseEnter:Connect(function()
		show(true)
	end)
	button.MouseLeave:Connect(function()
		show(false)
	end)
	button.SelectionGained:Connect(function()
		show(true)
	end)
	button.SelectionLost:Connect(function()
		show(false)
	end)
end

local function readCoins(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if coins ~= nil and coins:IsA("IntValue") then
		return coins.Value
	end
	return 0
end

function ShopGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("ShopGui must run on the client")
	end

	local config = loadConfig()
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
	panel.Size = UDim2.fromOffset(400, 540)
	panel.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = screen
	corner(panel, 12)

	-- The pop-in tween scales this, not the whole screen, so it does not
	-- fight the ResponsiveScale that UiScale puts on the ScreenGui.
	local pop = Instance.new("UIScale")
	pop.Name = "PopScale"
	pop.Scale = 1
	pop.Parent = panel

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = GOLD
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
	title.TextColor3 = INK
	title.Text = "Quartermaster"
	title.LayoutOrder = 1
	title.Parent = panel
	Accessibility.text(title, 28)

	local wallet = Instance.new("TextLabel")
	wallet.Name = "Wallet"
	wallet.BackgroundTransparency = 1
	wallet.BorderSizePixel = 0
	wallet.Size = UDim2.new(1, 0, 0, 24)
	wallet.FontFace = boldFont()
	wallet.TextColor3 = GOLD
	wallet.Text = ""
	wallet.LayoutOrder = 2
	wallet.Parent = panel
	Accessibility.text(wallet, 18)

	local coinItems: { CoinItem } = {}

	local function buyButton(name: ShopItem, price: number, detail: string, color: Color3, order: number): TextButton
		local button = Instance.new("TextButton")
		button.Name = name
		button.Size = UDim2.new(1, 0, 0, 84)
		button.BackgroundColor3 = color
		button.BackgroundTransparency = 0
		button.BorderSizePixel = 0
		button.AutoButtonColor = true
		button.Selectable = true
		button.FontFace = boldFont()
		button.TextColor3 = Color3.fromRGB(255, 255, 255)
		button.TextWrapped = true
		button.Text = string.format("%s\n%d coins", name, price)
		button.LayoutOrder = order
		button.Parent = panel
		corner(button, 10)
		focusRing(button)
		Accessibility.text(button, 24)
		button.Activated:Connect(function()
			shopBuy:FireServer(name)
		end)
		table.insert(coinItems, { button = button, price = price, label = name, detail = detail })
		return button
	end

	local speedButton = buyButton("Speed", config.SPEED_PRICE, "faster for good", Color3.fromRGB(28, 122, 78), 3)
	buyButton("Shield", config.SHIELD_PRICE, "blocks one drone hit", Color3.fromRGB(36, 92, 168), 4)

	local packReady = Ids.COIN_PACK_PRODUCT_ID > 0
	local pack = Instance.new("TextButton")
	pack.Name = "CoinPack"
	pack.Size = UDim2.new(1, 0, 0, 84)
	pack.BackgroundColor3 = if packReady then Color3.fromRGB(168, 112, 28) else SLATE
	pack.BorderSizePixel = 0
	pack.AutoButtonColor = true
	pack.Selectable = true
	pack.FontFace = boldFont()
	pack.TextColor3 = Color3.fromRGB(255, 255, 255)
	pack.TextWrapped = true
	pack.Text = if packReady
		then string.format("Coin Pack\n%d coins", config.COIN_PACK_COINS)
		else "Coin Pack\nset COIN_PACK_PRODUCT_ID"
	pack.LayoutOrder = 5
	pack.Parent = panel
	corner(pack, 10)
	focusRing(pack)
	Accessibility.text(pack, 24)
	pack.Activated:Connect(function()
		shopBuy:FireServer("CoinPack")
	end)

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Size = UDim2.new(1, 0, 0, 44)
	close.BackgroundColor3 = SLATE
	close.BorderSizePixel = 0
	close.AutoButtonColor = true
	close.Selectable = true
	close.FontFace = boldFont()
	close.TextColor3 = INK
	close.Text = "Close"
	close.LayoutOrder = 6
	close.Parent = panel
	corner(close, 8)
	focusRing(close)
	Accessibility.text(close, 20)

	-- Coins you have against each price. The server still decides; a dim
	-- button only tells you what it will say.
	local function refresh()
		local coins = readCoins(player)
		wallet.Text = string.format("You have %d coins", coins)
		for _, item in coinItems do
			local short = item.price - coins
			if short > 0 then
				item.button.BackgroundTransparency = 0.55
				item.button.Text = string.format("%s\n%d coins, need %d more", item.label, item.price, short)
			else
				item.button.BackgroundTransparency = 0
				item.button.Text = string.format("%s\n%d coins, %s", item.label, item.price, item.detail)
			end
		end
	end

	local activeTween: Tween? = nil

	local function animate(scale: number, done: (() -> ())?)
		if activeTween ~= nil then
			activeTween:Cancel()
			activeTween = nil
		end
		if Accessibility.reducedMotion() then
			pop.Scale = 1
			if done then
				done()
			end
			return
		end
		local info = TweenInfo.new(config.UI_TWEEN_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local tween = TweenService:Create(pop, info, { Scale = scale })
		activeTween = tween
		if done then
			tween.Completed:Once(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed then
					done()
				end
			end)
		end
		tween:Play()
	end

	local function hide()
		Controls.unbind("CloseShop")
		if GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(panel) then
			GuiService.SelectedObject = nil
		end
		animate(CLOSED_SCALE, function()
			panel.Visible = false
		end)
	end

	local function show()
		refresh()
		if not panel.Visible then
			pop.Scale = CLOSED_SCALE
			panel.Visible = true
		end
		animate(1, nil)
		Controls.bind("CloseShop", Controls.onPress(hide))
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = speedButton
		end
	end

	close.Activated:Connect(hide)

	UiScale.attach(screen)
	screen.Parent = playerGui

	task.spawn(function()
		local stats = player:WaitForChild("leaderstats", 15)
		local coins = stats and stats:WaitForChild("Coins", 15)
		if coins ~= nil and coins:IsA("IntValue") then
			coins:GetPropertyChangedSignal("Value"):Connect(function()
				if panel.Visible then
					refresh()
				end
			end)
		end
	end)

	shopOpen.OnClientEvent:Connect(show)
end

return ShopGui
