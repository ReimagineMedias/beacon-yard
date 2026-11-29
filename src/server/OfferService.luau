--!strict

-- Contextual offers players can respect (m16), the monetization-design
-- lesson's game half. The only offer moment is right after a drill the
-- player barely survived (or did not): that is when a Shield is worth
-- something to them. OfferRules (the monetization-design challenge,
-- finished) decides, and its limits are the point:
--
--   never during a drill, at most MAX_PER_SESSION per visit, one per
--   COOLDOWN_SECONDS, none right after a purchase or with a shield up;
--   coins first (a Shield the player can already afford), Robux only
--   after MIN_DRILLS_FOR_ROBUX drills, and plain copy with no pressure
--   words or countdowns.
--
-- OfferService listens to RoundService.drillEnded, which fires as the phase
-- becomes Cooldown with each player's { downed, endHealth }. It keeps two
-- counters per visit (offers shown, and when the last offer and the last
-- purchase happened) and reads coins, shields and drills played from the
-- profile.
--
-- The offer goes to the client on the Offer remote (kind, and the coin
-- price for the Shield). The server sends no Robux price and no copy: the
-- client banner builds the line itself (OfferRules.copy), reading the Coin
-- Pack's price in the player's own currency from MarketplaceService, then
-- shows it with an Open shop button and a close button. Buying still
-- happens in the shop, through the normal ShopBuy request, so the
-- purchase path and its checks are the same as the shop's.
--
-- Config.OFFER_ROBUX_ARM is false: a Coin Pack decision becomes no offer.
-- Ship the Shield arm first, measure it, then turn the Robux arm on.
-- Every offer shown is a custom analytics event, to compare with buys.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Signal = require(Shared:WaitForChild("Signal"))
local OfferRules = require(Shared:WaitForChild("OfferRules"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local GameEvents = require(script.Parent.GameEvents)
local PlayerScopes = require(script.Parent.PlayerScopes)
local Remotes = require(script.Parent.Remotes)
local FlagService = require(script.Parent.FlagService)

type Session = { offers: number, lastOfferAt: number?, lastPurchaseAt: number? }

local OfferService = {}
OfferService.deps = { "Analytics", "DataService", "FlagService", "PlayerScopes", "Remotes", "RoundService" }

-- Each player's scope removes their entry when they leave.
local sessions: { [Player]: Session } = {}
local started = false

local function sessionOf(player: Player): Session
	local session = sessions[player]
	if session == nil then
		session = { offers = 0 }
		sessions[player] = session
	end
	return session
end

local function shieldCharges(player: Player): number
	local value = player:GetAttribute("ShieldCharges")
	return if typeof(value) == "number" then value else 0
end

-- Decides and sends the offer for one player whose drill just ended.
-- Returns the decision and its reason, for the playtest.
function OfferService.afterDrill(player: Player, result: OfferRules.DrillResult, now: number): (string, string)
	-- Kill switch (m17): offers_enabled = false.
	if not FlagService.enabled("offers") then
		return "none", "switched-off"
	end
	local data = DataService.tryGet(player)
	if data == nil then
		return "none", "no-profile"
	end
	local session = sessionOf(player)
	local kind, reason = OfferRules.decide({
		phase = "Cooldown",
		coins = data.coins,
		shieldCharges = shieldCharges(player),
		drillsPlayed = data.drills,
		offersThisSession = session.offers,
		lastOfferAt = session.lastOfferAt,
		lastPurchaseAt = session.lastPurchaseAt,
		now = now,
	}, result)
	if kind == "none" then
		return kind, reason
	end
	if kind == "coin-pack" and not Config.OFFER_ROBUX_ARM then
		return "none", "robux-arm-off"
	end
	session.offers += 1
	session.lastOfferAt = now
	Remotes.get("Offer"):FireClient(player, kind, if kind == "shield" then OfferRules.SHIELD_PRICE else nil)
	local fields: { string } = { kind }
	Analytics.log(player, "offer_shown", session.offers, fields)
	return kind, reason
end

local function onPlayerAdded(player: Player)
	PlayerScopes.For(player):Add(function()
		sessions[player] = nil
	end)
end

function OfferService.start(deps: { RoundService: { drillEnded: Signal.Signal<{ [Player]: OfferRules.DrillResult }> } })
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	-- A purchase anywhere starts the "just bought" quiet period.
	GameEvents.fired:Connect(function(player: Player, event: string)
		if event == "purchase" or event == "upgrade" then
			sessionOf(player).lastPurchaseAt = workspace:GetServerTimeNow()
		end
	end)
	-- The drill is over and the phase is Cooldown: decide for each player.
	deps.RoundService.drillEnded:Connect(function(results: { [Player]: OfferRules.DrillResult })
		local now = workspace:GetServerTimeNow()
		for player, result in results do
			if player.Parent ~= nil then
				OfferService.afterDrill(player, result, now)
			end
		end
	end)
end

return OfferService
