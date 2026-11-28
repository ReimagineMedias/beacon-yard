--!strict

-- The shop screen as React components. A component is a function from
-- props and state to a description of Instances. When state changes,
-- React runs the function again and changes only the Instances that
-- differ, so nothing here creates, parents or destroys an Instance by
-- hand. Compare ShopGui at m07-feel, which did all of that line by line.
--
-- State comes from two places the server owns: the player's replicated
-- state (Store, from m15: coins and the Speed Pass) and the ShopOpen
-- remote (plus openRequested, a client signal for screens such as the
-- offer banner). Each is read in a hook (useState holds the value, useEffect subscribes and
-- cleans up). Buttons are still requests: pressing one fires ShopBuy and
-- the server decides.
--
-- The Robux price on the Coin Pack and Speed Pass buttons is read once
-- when the panel mounts, with MarketplaceService:GetProductInfoAsync
-- inside pcall. It is never typed in, so regional pricing and price tests
-- show up on their own. If the call fails the button just says Robux.
--
-- React-lua names an Instance after the key it was given, so every child
-- below sits in a table under the name the tests and the HUD expect
-- (Panel, Speed, SpeedPass, Close...).

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Accessibility)
local Store = require(script.Parent.Store)
local Controls = require(script.Parent.Controls)
local Localize = require(script.Parent.Localize)

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local ShopLabels = require(sharedFolder:WaitForChild("ShopLabels"))
local GeneratedTypes = require(sharedFolder:WaitForChild("GeneratedTypes"))
local Signal = require(sharedFolder:WaitForChild("Signal"))
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("React"))

local e = React.createElement

local GOLD = Color3.fromRGB(232, 184, 74)
local INK = Color3.fromRGB(245, 247, 250)
local WHITE = Color3.fromRGB(255, 255, 255)
local SLATE = Color3.fromRGB(48, 52, 60)
local CLOSED_SCALE = 0.92

export type ShopItem = GeneratedTypes.ItemId

export type ShopProps = {
	prices: { speed: number, shield: number, packCoins: number, passBonus: number },
	packReady: boolean,
	passReady: boolean,
	packProductId: number,
	passId: number,
	openRequested: Signal.Signal<>,
	tweenSeconds: number,
	shopOpen: RemoteEvent,
	shopBuy: RemoteEvent,
}

type ButtonProps = {
	order: number,
	color: Color3,
	text: string,
	dim: boolean,
	textScale: number,
	buttonRef: { current: TextButton? }?,
	onActivated: () -> (),
}

-- PriceInRobux of a product or game pass, or nil if it is not set up or
-- the call fails.
local function robuxPrice(id: number, infoType: Enum.InfoType): number?
	if id <= 0 then
		return nil
	end
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, infoType)
	end)
	if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
		return info.PriceInRobux
	end
	return nil
end

local function boldFont(): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
end

-- One of the four item buttons. The gold ring shows while the mouse is
-- over it or a gamepad has it selected.
local function ShopButton(props: ButtonProps)
	local focused, setFocused = React.useState(false)
	local function focus()
		setFocused(true)
	end
	local function blur()
		setFocused(false)
	end
	return e("TextButton", {
		Size = UDim2.new(1, 0, 0, 84),
		BackgroundColor3 = props.color,
		BackgroundTransparency = if props.dim then 0.55 else 0,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Selectable = true,
		FontFace = boldFont(),
		TextColor3 = WHITE,
		TextWrapped = true,
		TextSize = math.floor(24 * props.textScale + 0.5),
		Text = props.text,
		LayoutOrder = props.order,
		ref = props.buttonRef,
		[React.Event.Activated] = props.onActivated,
		[React.Event.MouseEnter] = focus,
		[React.Event.MouseLeave] = blur,
		[React.Event.SelectionGained] = focus,
		[React.Event.SelectionLost] = blur,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
		Focus = e("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = GOLD,
			Thickness = 2,
			Enabled = focused,
		}),
	})
end

local function ShopApp(props: ShopProps)
	local player = Players.LocalPlayer
	if player == nil then
		error("ShopApp must run on the client")
	end

	local open, setOpen = React.useState(false)
	local startCoins: number = Store.read("coins")
	local startOwned: boolean = Store.read("speedPass")
	local coins, setCoins = React.useState(startCoins)
	local owned, setOwned = React.useState(startOwned)
	local textScale, setTextScale = React.useState(Accessibility.textScale())
	-- Counts up when the player's Translator arrives, so the labels are
	-- described again in their language.
	local _language, setLanguage = React.useState(0)
	local packRobux, setPackRobux = React.useState(nil :: number?)
	local passRobux, setPassRobux = React.useState(nil :: number?)
	local popRef = React.useRef(nil :: UIScale?)
	local speedRef = React.useRef(nil :: TextButton?)

	-- The server opens the shop for this player alone.
	React.useEffect(function()
		local connection = props.shopOpen.OnClientEvent:Connect(function()
			local current: number = Store.read("coins")
			setCoins(current)
			setOpen(true)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})

	-- A screen on the client (the offer banner) can ask for the panel too.
	React.useEffect(function()
		local connection = props.openRequested:Connect(function()
			local current: number = Store.read("coins")
			setCoins(current)
			setOpen(true)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})

	-- The Robux prices, read once when the panel mounts.
	React.useEffect(function()
		local cancelled = false
		task.spawn(function()
			local pack = robuxPrice(props.packProductId, Enum.InfoType.Product)
			local pass = robuxPrice(props.passId, Enum.InfoType.GamePass)
			if not cancelled then
				setPackRobux(pack)
				setPassRobux(pass)
			end
		end)
		return function()
			cancelled = true
		end
	end, {})

	-- Coins and the Speed Pass come from the player's replicated state
	-- (Store, m15), the same copy the HUD reads.
	React.useEffect(function()
		local stopCoins = Store.watch("coins", setCoins)
		local stopPass = Store.watch("speedPass", setOwned)
		return function()
			stopCoins()
			stopPass()
		end
	end, {})

	-- The Translator loads in the background. English shows until it does.
	React.useEffect(function()
		local cancelled = false
		task.spawn(function()
			Localize.load()
			if not cancelled then
				setLanguage(1)
			end
		end)
		return function()
			cancelled = true
		end
	end, {})

	-- Larger text is a player option. onChanged also runs once now.
	React.useEffect(function()
		return Accessibility.onChanged(function()
			setTextScale(Accessibility.textScale())
		end)
	end, {})

	-- While the panel is open: B closes it on a gamepad, the first button
	-- is selected, and the panel pops in unless motion is reduced.
	React.useEffect(function(): (() -> ())?
		if not open then
			return nil
		end
		Controls.bind(
			"CloseShop",
			Controls.onPress(function()
				setOpen(false)
			end)
		)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = speedRef.current
		end
		local pop = popRef.current
		if pop ~= nil and not Accessibility.reducedMotion() then
			pop.Scale = CLOSED_SCALE
			local info = TweenInfo.new(props.tweenSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			TweenService:Create(pop, info, { Scale = 1 }):Play()
		end
		return function()
			Controls.unbind("CloseShop")
			local selected = GuiService.SelectedObject
			if selected ~= nil and selected == speedRef.current then
				GuiService.SelectedObject = nil
			end
		end
	end, { open })

	local function buy(item: ShopItem)
		return function()
			props.shopBuy:FireServer(item)
		end
	end

	local prices = props.prices
	local t = Localize.t
	local function textSize(base: number): number
		return math.floor(base * textScale + 0.5)
	end

	return e("Frame", {
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(400, 636),
		BackgroundColor3 = Color3.fromRGB(14, 18, 24),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Visible = open,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
		PopScale = e("UIScale", { Scale = 1, ref = popRef }),
		Stroke = e("UIStroke", { Color = GOLD, Thickness = 1.5 }),
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, 18),
			PaddingBottom = UDim.new(0, 18),
			PaddingLeft = UDim.new(0, 18),
			PaddingRight = UDim.new(0, 18),
		}),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}),
		Title = e("TextLabel", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 40),
			FontFace = boldFont(),
			TextSize = textSize(28),
			TextColor3 = INK,
			Text = t("shop.title"),
			LayoutOrder = 1,
		}),
		Wallet = e("TextLabel", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 24),
			FontFace = boldFont(),
			TextSize = textSize(18),
			TextColor3 = GOLD,
			Text = ShopLabels.wallet(coins, t),
			LayoutOrder = 2,
		}),
		Speed = e(ShopButton, {
			order = 3,
			color = Color3.fromRGB(28, 122, 78),
			text = ShopLabels.item(t("shop.speed"), prices.speed, coins, t("shop.speed.detail"), t),
			dim = coins < prices.speed,
			textScale = textScale,
			buttonRef = speedRef,
			onActivated = buy("Speed"),
		}),
		Shield = e(ShopButton, {
			order = 4,
			color = Color3.fromRGB(36, 92, 168),
			text = ShopLabels.item(t("shop.shield"), prices.shield, coins, t("shop.shield.detail"), t),
			dim = coins < prices.shield,
			textScale = textScale,
			onActivated = buy("Shield"),
		}),
		CoinPack = e(ShopButton, {
			order = 5,
			color = if props.packReady then Color3.fromRGB(168, 112, 28) else SLATE,
			text = ShopLabels.pack(props.packReady, prices.packCoins, t, packRobux),
			dim = false,
			textScale = textScale,
			onActivated = buy("CoinPack"),
		}),
		SpeedPass = e(ShopButton, {
			order = 6,
			color = if props.passReady then Color3.fromRGB(112, 56, 168) else SLATE,
			text = ShopLabels.pass(props.passReady, owned, prices.passBonus, t, passRobux),
			dim = false,
			textScale = textScale,
			onActivated = buy("SpeedPass"),
		}),
		Close = e("TextButton", {
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundColor3 = SLATE,
			BorderSizePixel = 0,
			AutoButtonColor = true,
			Selectable = true,
			FontFace = boldFont(),
			TextSize = textSize(20),
			TextColor3 = INK,
			Text = t("shop.close"),
			LayoutOrder = 7,
			[React.Event.Activated] = function()
				setOpen(false)
			end,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 8) }),
		}),
	})
end

return ShopApp
