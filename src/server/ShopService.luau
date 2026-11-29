--!strict
-- ProximityPrompt.Triggered tells the server which player is at the
-- quartermaster. That player alone receives ShopOpen. ShopBuy is a request:
-- the server looks the item up by id in data/items.json, then runs the one
-- handler for the row's kind, which checks the price from the row and the
-- saved profile before it spends coins. Every coin spent is an economy
-- sink event, and the first purchase is the last onboarding step.
--
-- The kinds (data/items.json):
--   upgrade     bought once and kept (Speed)
--   consumable  bought and used up (Shield)
--   upkeep      the wrench repair, charged by UpgradeService (Repair)
--   rebuild     the prestige reset, run by UpgradeService (Rebuild)
--   pack, pass  Robux: the handler only opens the Roblox purchase prompt
--               for the id that the row's productKey names in Ids.luau.
-- A new row of one of these kinds needs no code here. A new upgrade or
-- consumable still needs its effect in UPGRADES or CONSUMABLES below.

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

local Types = require(sharedFolder:WaitForChild("Types"))
local Content = require(sharedFolder:WaitForChild("Content"))
local LiveFlags = require(sharedFolder:WaitForChild("LiveFlags"))
local GeneratedTypes = require(sharedFolder:WaitForChild("GeneratedTypes"))
local Ids = require(sharedFolder:WaitForChild("Ids"))
local RemoteGuard = require(script.Parent.RemoteGuard)
local GameEvents = require(script.Parent.GameEvents)
local FlagService = require(script.Parent.FlagService)
local UpgradeService = require(script.Parent.UpgradeService)
local Remotes = require(childModule(serverFolder, "Remotes")) :: {
	get: (name: string) -> RemoteEvent,
}
local Analytics = require(childModule(serverFolder, "Analytics")) :: {
	log: (player: Player, eventName: string, value: number?) -> (),
	onboarding: (player: Player, step: "StartedDrill" | "SurvivedDrill" | "FirstPurchase") -> boolean,
	coinSource: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
	coinSink: (player: Player, amount: number, balance: number, transactionType: string, sku: string) -> (),
}
local MonetizationService = require(childModule(serverFolder, "MonetizationService")) :: {
	prompt: (player: Player) -> (),
}
local PassService = require(childModule(serverFolder, "PassService")) :: {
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
ShopService.deps = {
	"Analytics",
	"DataService",
	"FlagService",
	"MapBuilder",
	"MonetizationService",
	"PassService",
	"RemoteGuard",
	"Remotes",
	"UpgradeService",
}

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

type ItemRow = GeneratedTypes.ItemRow

-- What an upgrade or a consumable does once it is paid for, by item id.
-- owned says the player cannot buy it again; grant applies it.
type Effect = {
	owned: (player: Player) -> boolean,
	deny: string,
	grant: (player: Player) -> (),
}

local UPGRADES: { [string]: Effect } = {
	Speed = {
		owned = function(player: Player): boolean
			return DataService.get(player).speedOwned
		end,
		deny = "Already owned",
		grant = function(player: Player)
			DataService.setSpeedOwned(player, true)
			DataService.applySpeed(player)
		end,
	},
}

local CONSUMABLES: { [string]: Effect } = {
	Shield = {
		owned = function(player: Player): boolean
			return shieldCharges(player) >= 1
		end,
		deny = "Shield already up",
		grant = function(player: Player)
			player:SetAttribute("ShieldCharges", 1)
		end,
	},
}

-- Spends the row's coin price and applies the effect. Upgrades and
-- consumables differ only in which table holds the effect.
local function buyWithCoins(player: Player, item: ItemRow, effects: { [string]: Effect })
	local effect = effects[item.id]
	local price = item.price
	if effect == nil or price == nil then
		feedback(player, "deny", "Unknown item")
		return
	end
	if effect.owned(player) then
		feedback(player, "deny", effect.deny)
		return
	end
	if not DataService.trySpend(player, price) then
		feedback(player, "deny", "Not enough coins")
		return
	end
	effect.grant(player)
	local balance = DataService.get(player).coins
	Analytics.coinSink(player, price, balance, Enum.AnalyticsEconomyTransactionType.Shop.Name, item.id)
	Analytics.onboarding(player, "FirstPurchase")
	GameEvents.fire(player, "purchase")
	feedback(player, "buy", item.id)
end

-- The Ids.luau key behind each productKey in items.json.
local ID_KEYS = {
	COIN_PACK = "COIN_PACK_PRODUCT_ID",
	SPEED_PASS = "SPEED_PASS_ID",
}

-- The Roblox id a Robux row names, or nil when its productKey is not in
-- ID_KEYS or Ids.luau. The id is 0 until it is set in Ids.local.luau.
local function robuxId(item: ItemRow): number?
	local idKey = ID_KEYS[item.productKey or ""]
	if idKey == nil then
		return nil
	end
	return ((Ids :: unknown) :: { [string]: number })[idKey]
end

-- A Robux row only opens the prompt; the receipt or the pass event grants
-- the item later, in MonetizationService and PassService. Those two refuse
-- the prompt with their own message while the id is 0 (or the pass is owned).
local function promptRobux(prompt: (player: Player) -> ()): (player: Player, item: ItemRow) -> ()
	return function(player: Player, item: ItemRow)
		if robuxId(item) == nil then
			feedback(player, "deny", "Unknown item")
			return
		end
		prompt(player)
	end
end

-- One handler per kind of row.
local HANDLERS: { [string]: (player: Player, item: ItemRow) -> () } = {
	upgrade = function(player: Player, item: ItemRow)
		buyWithCoins(player, item, UPGRADES)
	end,
	consumable = function(player: Player, item: ItemRow)
		buyWithCoins(player, item, CONSUMABLES)
	end,
	upkeep = function(player: Player, _item: ItemRow)
		UpgradeService.repair(player)
	end,
	-- The Rebuild (m16): resets coins, tiers and Speed for a lasting bonus.
	rebuild = function(player: Player, _item: ItemRow)
		UpgradeService.rebuild(player)
	end,
	pack = promptRobux(function(player: Player)
		MonetizationService.prompt(player)
	end),
	pass = promptRobux(function(player: Player)
		PassService.prompt(player)
	end),
}

function ShopService.start(deps: { MapBuilder: { handles: () -> { shopPrompt: ProximityPrompt } } })
	if started then
		return
	end
	started = true

	deps.MapBuilder.handles().shopPrompt.Triggered:Connect(function(player: Player)
		Remotes.get("ShopOpen"):FireClient(player)
	end)

	-- RemoteGuard checks the rate, the item name and the profile (m15).
	RemoteGuard.connect("ShopBuy", function(player: Player, item: unknown)
		ShopService.purchase(player, item)
	end)
end

-- Wrench repair (m16): 20 coins once the wrench has worn out (every 5
-- drills), coin sink sku WrenchRepair. Returns what happened.
function ShopService.buyRepair(player: Player): string
	return UpgradeService.repair(player)
end

-- One upgrade tier. tier must be the next one, so a double click or a
-- stale panel cannot buy twice; sinks are WrenchTier_<n> and
-- ShieldTier_<n>. track is "Wrench" or "DroneShield".
function ShopService.buyUpgrade(player: Player, track: "Wrench" | "DroneShield", tier: number): string
	if tier ~= UpgradeService.tier(player, track) + 1 then
		feedback(player, "deny", "That tier is not next")
		return "stale"
	end
	return UpgradeService.buy(player, track)
end

local function purchase(player: Player, item: unknown)
	-- Kill switch (m17): shop_enabled = false in Experience Configs closes
	-- the shop within one config read. Receipts for purchases already made
	-- still arrive through MonetizationService.
	if not FlagService.shopEnabled() then
		feedback(player, "deny", LiveFlags.pausedMessage("shop"))
		return
	end
	local row = Content.findItem(item)
	local handler = if row ~= nil then HANDLERS[row.kind] else nil
	if row == nil or handler == nil then
		feedback(player, "deny", "Unknown item")
		return
	end
	handler(player, row)
end

-- Every shop request. An unexpected error is caught, printed with the
-- place version and server id (so a report from one bad server or one
-- bad build can be traced), and the player told nothing was charged:
-- every spend happens through trySpend, after the checks that can fail.
function ShopService.purchase(player: Player, item: unknown)
	local ok = xpcall(purchase, function(message: unknown)
		warn(
			string.format(
				"[Shop] %s failed for %d on place version %d, server %s: %s",
				tostring(item),
				player.UserId,
				game.PlaceVersion,
				if game.JobId ~= "" then game.JobId else "studio",
				tostring(message)
			)
		)
	end, player, item)
	if not ok then
		feedback(player, "deny", "Something went wrong. Try again in a moment")
	end
end

return ShopService
