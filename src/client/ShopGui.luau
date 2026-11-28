--!strict

-- The shop screen, mounted with React. This file only does what React
-- cannot: it makes the ScreenGui, scales it for the device, and hands it
-- to a React root. Everything inside, the buttons, the coins and the
-- pop-in, is the ShopApp component.
--
-- A button is a request, not a purchase. It fires ShopBuy and the server
-- checks the item, the price from Config and the saved profile. The
-- Coin Pack and the Speed Pass cost Robux, so their buttons ask the
-- server to open the Roblox prompt. Until COIN_PACK_PRODUCT_ID and
-- SPEED_PASS_ID are set in Ids.luau, those buttons say so.
--
-- requestOpen lets other client screens open the panel (the offer banner
-- does). The server owns ShopOpen, which a client cannot fire at itself,
-- so this is a client-side signal the panel listens to as well.
--
-- The ScreenGui is made here and the panel goes into it through a portal.
-- A React root empties its container when it first renders, so the
-- ResponsiveScale that UiScale adds would be lost if it were the root.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopApp = require(script.Parent.ShopApp)

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(sharedFolder:WaitForChild("Signal"))
local UiScale = require(sharedFolder:WaitForChild("UiScale")) :: {
	attach: (gui: ScreenGui) -> (),
}
local Ids = require(sharedFolder:WaitForChild("Ids")) :: {
	COIN_PACK_PRODUCT_ID: number,
	SPEED_PASS_ID: number,
}
local Config = require(sharedFolder:WaitForChild("Config")) :: {
	SPEED_PRICE: number,
	SHIELD_PRICE: number,
	COIN_PACK_COINS: number,
	PASS_SPEED_BONUS: number,
	UI_TWEEN_SECONDS: number,
}

local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("React"))
local ReactRoblox = require(Packages:WaitForChild("ReactRoblox"))

local ShopGui = {}

local openRequested = Signal.new() :: Signal.Signal<>

-- Opens the shop panel from another client screen.
function ShopGui.requestOpen()
	openRequested:Fire()
end

local function remoteEvent(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local child = folder:WaitForChild(name)
	if not child:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return child
end

function ShopGui.start()
	local player = Players.LocalPlayer
	if player == nil then
		error("ShopGui must run on the client")
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "BeaconShop"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 20
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.IgnoreGuiInset = false
	UiScale.attach(screen)
	screen.Parent = playerGui

	local app: ShopApp.ShopProps = {
		prices = {
			speed = Config.SPEED_PRICE,
			shield = Config.SHIELD_PRICE,
			packCoins = Config.COIN_PACK_COINS,
			passBonus = Config.PASS_SPEED_BONUS,
		},
		packReady = Ids.COIN_PACK_PRODUCT_ID > 0,
		passReady = Ids.SPEED_PASS_ID > 0,
		packProductId = Ids.COIN_PACK_PRODUCT_ID,
		passId = Ids.SPEED_PASS_ID,
		openRequested = openRequested,
		tweenSeconds = Config.UI_TWEEN_SECONDS,
		shopOpen = remoteEvent("ShopOpen"),
		shopBuy = remoteEvent("ShopBuy"),
	}

	-- The root lives in a detached Folder. The portal puts the panel in
	-- the ScreenGui, under the name Panel.
	local root = ReactRoblox.createRoot(Instance.new("Folder"))
	root:render(ReactRoblox.createPortal(
		React.createElement(React.Fragment, nil, {
			Panel = React.createElement(ShopApp, app),
		}),
		screen
	))
end

return ShopGui
