--!strict

-- The exchange (Track C): players list items for coins and buy each
-- other's listings, across servers. ExchangeLedger does the hard part (see
-- its header); this service is the part around it: the real DataStores, the
-- two remotes, the player's inventory and coins, the policy gate and the
-- MessagingService nudge.
--
--   ExchangeList(item, qty, price)             list items from the stash
--   ExchangeBuy(listingId, item, qty, price)   buy a listing at the terms seen
--
-- Both go through RemoteGuard (rate, argument limits, the `exchange` kill
-- switch). Trading needs a device that may trade (DeviceTrustService) and a
-- player that Roblox's policy lets trade paid items (PolicyProbe reads
-- IsPaidItemTradingAllowed); the ledger asks canTrade for the seller when
-- listing and for the buyer when claiming.
--
-- The steps around the ledger, in the order that cannot lose anything:
--   list   take the items out of the stash, ask the ledger, give them back
--          if it refuses
--   buy    take the coins, write the purchase into the profile (pending),
--          claim, then hand over the item and clear the pending record in
--          one step. A refusal gives the coins back. "unavailable" keeps the
--          purchase: the same purchase id is claimed again after a pause and
--          when the profile next loads, and a claim with the same id is safe
--          to repeat.
--   sale   settle credits the seller's mailbox (ExchangeMail pays it once per
--          listing id when their profile loads, or when this server hears the
--          nudge). A settle that failed is tried again every minute.
--
-- While ExchangeLedger is still the stub (STUB is true), the service starts
-- switched off with one print and connects nothing.
--
-- Studio only: ServerScriptService.ExchangeGrant is a BindableFunction
-- (userId, item, qty) that puts items in a player's stash, so two test
-- players have something to sell. Nothing in the game hands out exchange
-- items yet.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ExchangeLedger = require(Shared:WaitForChild("ExchangeLedger"))
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))

local DataMigration = require(script.Parent.DataMigration)
local DataService = require(script.Parent.DataService)
local DeviceTrustService = require(script.Parent.DeviceTrustService)
local FlagService = require(script.Parent.FlagService)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Remotes = require(script.Parent.Remotes)

type ExchangePurchase = DataMigration.ExchangePurchase
type Ledger = ExchangeLedger.Ledger

local RETRY_SECONDS = 3
local RETRY_LIMIT = 5
local SETTLE_RETRY_SECONDS = 60
-- What the buyer is told when the ledger could not reach its store.
local BUSY = "The exchange is busy. Your coins are kept; the purchase finishes on its own."

local ExchangeService = {}
ExchangeService.deps = { "DataService", "FlagService", "RemoteGuard", "Remotes" }

local started = false
local ledger: Ledger? = nil
-- Listings made on this server, for the ExchangeBoard attribute the test
-- players read: id to a line of text.
local board: { [string]: string } = {}
-- Claimed listings whose settle has not worked yet.
local unsettled: { [string]: boolean } = {}
-- Purchases being finished right now, by purchase id, so a retry and a
-- profile load never run the same one twice at once.
local running: { [string]: boolean } = {}

local function toast(player: Player, text: string)
	Remotes.fireClient("Feedback", player, "toast", text)
end

local function deny(player: Player, text: string)
	Remotes.fireClient("Feedback", player, "deny", text)
end

-- Whether Roblox's policy lets this player trade paid items. The probe sets
-- the attribute a moment after they join; a published server waits for it,
-- Studio (where the call can fail) does not.
local function policyAllows(player: Player): boolean
	local allowed = player:GetAttribute("PolicyIsPaidItemTradingAllowed")
	if typeof(allowed) == "boolean" then
		return allowed
	end
	return RunService:IsStudio()
end

-- The ledger's canTrade. A player on another server cannot be asked here:
-- that server asked when it listed or claimed for them.
local function mayTrade(userId: number): boolean
	local player = Players:GetPlayerByUserId(userId)
	if player == nil then
		return true
	end
	return DeviceTrustService.allows(player, "trading") and policyAllows(player)
end

local function publishBoard()
	local lines: { string } = {}
	for _, line in board do
		table.insert(lines, line)
	end
	table.sort(lines)
	local holder = script.Parent
	if holder ~= nil then
		holder:SetAttribute("ExchangeBoard", table.concat(lines, ";"))
	end
end

-- A sale: tell the seller's server. A seller on this server hears it at
-- once; every other server hears the message.
local function nudge(sellerId: number)
	local seller = Players:GetPlayerByUserId(sellerId)
	if seller ~= nil then
		task.spawn(DataService.applyExchangeMail, seller)
	end
	task.spawn(function()
		local ok, why = pcall(function()
			MessagingService:PublishAsync(Config.EXCHANGE_TOPIC, { u = sellerId })
		end)
		if not ok then
			warn("[Exchange] nudge failed (" .. tostring(why) .. ")")
		end
	end)
end

local function settle(listingId: string)
	local active = ledger
	if active == nil then
		return
	end
	local ok, settled = pcall(function(): boolean
		local done = active:settle(listingId)
		return done
	end)
	if ok and settled then
		unsettled[listingId] = nil
		board[listingId] = nil
		publishBoard()
	else
		unsettled[listingId] = true
	end
end

local function removePending(data: DataMigration.ProfileData, purchaseId: string)
	for index, pending in data.exchangePending do
		if pending.purchaseId == purchaseId then
			table.remove(data.exchangePending, index)
			return
		end
	end
end

local function pendingFor(data: DataMigration.ProfileData, purchaseId: string): ExchangePurchase?
	for _, pending in data.exchangePending do
		if pending.purchaseId == purchaseId then
			return pending
		end
	end
	return nil
end

-- Claims a pending purchase and finishes it. Safe to call again for the
-- same purchase: the ledger answers the same, and the item is handed over
-- only while the pending record exists.
local function finishPurchase(player: Player, data: DataMigration.ProfileData, purchaseId: string, attempt: number)
	local active = ledger
	if active == nil or running[purchaseId] or pendingFor(data, purchaseId) == nil then
		return
	end
	running[purchaseId] = true
	local pending = pendingFor(data, purchaseId) :: ExchangePurchase
	local offer: ExchangeLedger.Offer = { item = pending.item, qty = pending.qty, price = pending.price }
	local called, ok, reason = pcall(function()
		return active:claim(pending.listingId, player.UserId, purchaseId, offer)
	end)
	running[purchaseId] = nil
	if not called then
		warn("[Exchange] claim threw: " .. tostring(ok))
		ok, reason = false, "unavailable"
	end
	if pendingFor(data, purchaseId) == nil then
		return
	end
	if ok then
		-- One step: the item arrives and the record goes.
		removePending(data, purchaseId)
		data.exchangeItems[pending.item] = (data.exchangeItems[pending.item] or 0) + pending.qty
		toast(player, string.format("Bought %d %s for %d coins", pending.qty, pending.item, pending.price))
		settle(pending.listingId)
	elseif reason == "unavailable" then
		if attempt == 1 then
			toast(player, BUSY)
		end
		if attempt < RETRY_LIMIT then
			task.delay(RETRY_SECONDS, function()
				if player.Parent == Players then
					finishPurchase(player, data, purchaseId, attempt + 1)
				end
			end)
		end
	else
		removePending(data, purchaseId)
		DataService.addCoins(player, pending.price)
		deny(player, "That listing is gone or changed. Your coins are back.")
	end
end

local function onList(player: Player, ...: unknown)
	local active = ledger
	local item, qty, price = ...
	if active == nil or typeof(item) ~= "string" or typeof(qty) ~= "number" or typeof(price) ~= "number" then
		return
	end
	local data = DataService.tryGet(player)
	if data == nil then
		return
	end
	if not FlagService.enabled("exchange") then
		deny(player, LiveFlags.pausedMessage("exchange"))
		return
	end
	if not mayTrade(player.UserId) then
		deny(player, "Trading is not available for you")
		return
	end
	local have = data.exchangeItems[item] or 0
	if have < qty then
		deny(player, "You do not have that many " .. item)
		return
	end
	-- The items leave the stash before the ledger hears of the listing.
	data.exchangeItems[item] = have - qty
	local called, ok, result = pcall(function()
		return active:list(player.UserId, item, qty, price)
	end)
	if not called or not ok then
		data.exchangeItems[item] = (data.exchangeItems[item] or 0) + qty
		deny(player, "The listing was refused")
		return
	end
	local id = tostring(result)
	board[id] = string.format("%s:%s:%d:%d", id, item, qty, price)
	publishBoard()
	toast(player, string.format("Listed #%s: %d %s for %d coins", id, qty, item, price))
end

local function onBuy(player: Player, ...: unknown)
	local listingId, item, qty, price = ...
	if
		ledger == nil
		or typeof(listingId) ~= "string"
		or typeof(item) ~= "string"
		or typeof(qty) ~= "number"
		or typeof(price) ~= "number"
	then
		return
	end
	local data = DataService.tryGet(player)
	if data == nil then
		return
	end
	if not FlagService.enabled("exchange") then
		deny(player, LiveFlags.pausedMessage("exchange"))
		return
	end
	if not mayTrade(player.UserId) then
		deny(player, "Trading is not available for you")
		return
	end
	-- The coins leave first, so nothing can spend them while the ledger works.
	if not DataService.trySpend(player, price) then
		deny(player, "You do not have enough coins")
		return
	end
	local purchaseId = HttpService:GenerateGUID(false)
	table.insert(data.exchangePending, {
		listingId = listingId,
		purchaseId = purchaseId,
		item = item,
		qty = qty,
		price = price,
	})
	finishPurchase(player, data, purchaseId, 1)
end

-- Purchases that were waiting when the player left finish when they come back.
local function resume(player: Player)
	local data = DataService.tryGet(player)
	if data == nil then
		return
	end
	for _, pending in table.clone(data.exchangePending) do
		finishPurchase(player, data, pending.purchaseId, 1)
	end
end

local function store(name: string): ExchangeLedger.Store
	return (DataStoreService:GetDataStore(name) :: unknown) :: ExchangeLedger.Store
end

function ExchangeService.start()
	if started then
		return
	end
	started = true
	local marker = (ExchangeLedger :: unknown) :: { STUB: boolean? }
	if marker.STUB == true then
		print("[Exchange] ExchangeLedger is still the stub, so the exchange is off. Paste your finished ledger there.")
		return
	end
	local ok, built = pcall(function(): Ledger
		return ExchangeLedger.new(store(Config.EXCHANGE_STORE_NAME), store(Config.EXCHANGE_MAIL_NAME), {
			canTrade = mayTrade,
			nudge = nudge,
		})
	end)
	if not ok then
		warn("[Exchange] the exchange is off: no DataStore (" .. tostring(built) .. ")")
		return
	end
	ledger = built

	RemoteGuard.connect("ExchangeList", onList)
	RemoteGuard.connect("ExchangeBuy", onBuy)

	-- A sale on another server: pay the seller if they are here.
	task.spawn(function()
		local subscribed, why = pcall(function()
			MessagingService:SubscribeAsync(Config.EXCHANGE_TOPIC, function(message: { Data: unknown })
				local body = message.Data
				local userId = if typeof(body) == "table" then (body :: { u: unknown }).u else nil
				local seller = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
				if seller ~= nil then
					DataService.applyExchangeMail(seller)
				end
			end)
		end)
		if not subscribed then
			warn("[Exchange] no nudges on this server (" .. tostring(why) .. "); sellers are paid when they next load")
		end
	end)

	-- Purchases that were waiting when a player left, and settles that failed.
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(resume, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(resume, player)
	end
	task.spawn(function()
		while true do
			task.wait(SETTLE_RETRY_SECONDS)
			for listingId in table.clone(unsettled) do
				settle(listingId)
			end
		end
	end)

	if RunService:IsStudio() then
		local grant = Instance.new("BindableFunction")
		grant.Name = "ExchangeGrant"
		grant.Parent = ServerScriptService
		function grant.OnInvoke(userId: unknown, item: unknown, qty: unknown): boolean
			local player = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
			local data = if player ~= nil then DataService.tryGet(player) else nil
			if data == nil or typeof(item) ~= "string" or typeof(qty) ~= "number" then
				return false
			end
			data.exchangeItems[item] = (data.exchangeItems[item] or 0) + qty
			return true
		end
	end
end

return ExchangeService
