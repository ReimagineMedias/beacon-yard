--!strict
-- ProximityPrompt.Triggered tells the server which player is at the
-- quartermaster. That player alone receives ShopOpen. ShopBuy is a request:
-- the server checks the item, the price from Config, and the saved profile
-- before it spends coins, sets speed, or sets ShieldCharges to 1.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local serverFolder = script.Parent
if serverFolder == nil then
	error("ShopService is not parented")
end

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")

local function childModule(parent: Instance, name: string): ModuleScript
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name .. " must be a ModuleScript")
	end
	return child
end

local Types = require(childModule(sharedFolder, "Types"))
local Config = require(childModule(sharedFolder, "Config")) :: {
	SPEED_PRICE: number,
	SHIELD_PRICE: number,
}
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}
local Analytics = require(childModule(serverFolder, "Analytics")) :: {
	log: (player: Player, eventName: string, value: number?) -> (),
}
local MonetizationService = require(childModule(serverFolder, "MonetizationService")) :: {
	prompt: (player: Player) -> (),
}
local DataService = require(childModule(serverFolder, "DataService")) :: {
	get: (player: Player) -> Types.Profile,
	trySpend: (player: Player, amount: number) -> boolean,
	setSpeedOwned: (player: Player, owned: boolean) -> (),
	applySpeed: (player: Player) -> (),
}

type FeedbackKind = Types.FeedbackKind

local ShopService = {}

local started = false

local function feedback(player: Player, kind: FeedbackKind, text: string?)
	local event = Remotes.get("Feedback")
	if text == nil then
		event:FireClient(player, kind)
	else
		event:FireClient(player, kind, text)
	end
end

local function shieldCharges(player: Player): number
	local charges = player:GetAttribute("ShieldCharges")
	if typeof(charges) == "number" then
		return charges
	end
	return 0
end

local function buySpeed(player: Player)
	local profile = DataService.get(player)
	if profile.speedOwned then
		feedback(player, "deny", "Already owned")
		return
	end
	if not DataService.trySpend(player, Config.SPEED_PRICE) then
		feedback(player, "deny", "Not enough coins")
		return
	end
	DataService.setSpeedOwned(player, true)
	DataService.applySpeed(player)
	Analytics.log(player, "item_bought", Config.SPEED_PRICE)
	feedback(player, "buy", "Speed")
end

local function buyShield(player: Player)
	if shieldCharges(player) >= 1 then
		feedback(player, "deny", "Shield already up")
		return
	end
	if not DataService.trySpend(player, Config.SHIELD_PRICE) then
		feedback(player, "deny", "Not enough coins")
		return
	end
	player:SetAttribute("ShieldCharges", 1)
	Analytics.log(player, "item_bought", Config.SHIELD_PRICE)
	feedback(player, "buy", "Shield")
end

function ShopService.start(prompt: ProximityPrompt)
	if started then
		return
	end
	started = true

	prompt.Triggered:Connect(function(player: Player)
		Remotes.get("ShopOpen"):FireClient(player)
	end)

	Remotes.get("ShopBuy").OnServerEvent:Connect(function(player: Player, item: unknown)
		ShopService.purchase(player, item)
	end)
end

function ShopService.purchase(player: Player, item: unknown)
	if item == "Speed" then
		buySpeed(player)
		return
	end
	if item == "Shield" then
		buyShield(player)
		return
	end
	if item == "CoinPack" then
		MonetizationService.prompt(player)
		return
	end
	feedback(player, "deny", "Unknown item")
end

return ShopService
