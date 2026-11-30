--!strict

-- One gate in front of every remote a client can fire (m15). Up to m14
-- each handler checked its own arguments, and the shop had its own 0.5 s
-- gap. Now each remote has one rule in RemoteGuard.RULES, and connect()
-- checks, in order, before the handler runs:
--
--   rate        a token bucket per player per remote (TokenBucket). A
--               burst past the bucket is dropped, not queued.
--   schema      the argument types and limits (ArgSchema): a NaN, an
--               unknown shop item or an extra argument never reaches
--               the game code.
--   permission  an optional allow(player) for who may call it now.
--
-- A rejection is kept in a short log (RemoteGuard.recent) and printed at
-- most once per player per remote every LOG_SECONDS, so a flood cannot
-- flood the output. A rule with a strike kind fires RemoteGuard.strikes,
-- which StrikeService listens to: a signal, not a require, because the
-- guard sits under every service and must not depend on the ones above
-- it.
--
-- From m17, a rule may name a feature: when its kill switch is off
-- (FlagService.enabled), the call stops here, before the handler, and the
-- player gets the same "deny" toast the service would have sent
-- (LiveFlags.pausedMessage), so a paused feature never fails silently.
-- And the remotes only the server fires (RoundState, State, Feedback,
-- ShopOpen, HitConfirm, SwingSeen, Offer) listen for a client firing them, which no
-- real client does: each such call is a honeypot strike. The honeypot remote GrantCoins has no handler at all:
-- no real client ever fires it, so any call is a strike.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArgSchema = require(Shared:WaitForChild("ArgSchema"))
local TokenBucket = require(Shared:WaitForChild("TokenBucket"))
local Signal = require(Shared:WaitForChild("Signal"))
local Content = require(Shared:WaitForChild("Content"))
local LiveFlags = require(Shared:WaitForChild("LiveFlags"))
local Config = require(Shared:WaitForChild("Config"))
local ExchangeLedger = require(Shared:WaitForChild("ExchangeLedger"))

local Remotes = require(script.Parent.Remotes)
local PlayerScopes = require(script.Parent.PlayerScopes)
local ExploitWatch = require(script.Parent.ExploitWatch)
local FlagService = require(script.Parent.FlagService)

export type Rule = {
	schema: ArgSchema.Schema,
	-- Bucket size and refill per second.
	burst: number,
	perSecond: number,
	allow: ((player: Player) -> (boolean, string?))?,
	-- A LiveFlags kill switch name ("shop" reads shop_enabled).
	feature: string?,
	-- Strikes recorded for a rate or schema rejection; nil records none.
	rateStrike: ExploitWatch.Kind?,
	schemaStrike: ExploitWatch.Kind?,
}

export type Rejection = { at: number, remote: string, userId: number, reason: string }

local LOG_SECONDS = 10
local RECENT_LIMIT = 100

local RemoteGuard = {}
RemoteGuard.deps = { "FlagService", "PlayerScopes", "Remotes" }

-- Fires (player, kind) for every rejection that earns a strike.
RemoteGuard.strikes = Signal.new() :: Signal.Signal<Player, ExploitWatch.Kind>

local function hasProfile(player: Player): (boolean, string?)
	return player:FindFirstChild("leaderstats") ~= nil, "profile not loaded"
end

local function alive(player: Player): (boolean, string?)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.Health > 0, "not alive"
end

-- The item names ShopBuy accepts: every id in data/items.json.
local ITEM_IDS: { string } = {}
for _, item in Content.files().items do
	table.insert(ITEM_IDS, item.id)
end

-- One rule per client-to-server remote. A remote missing here cannot be
-- connected through the guard, which is the point.
RemoteGuard.RULES = {
	Swing = {
		schema = {
			{ type = "Vector3", maxMagnitude = 100000 },
			{ type = "Vector3", maxMagnitude = 100000 },
			-- The drone packet the client was drawing: the older packet's
			-- seq and the blend fraction (DroneService.sentTime). Absent
			-- when no drone was on screen.
			{ type = "number", optional = true, integer = true, min = 0, max = 65535 },
			{ type = "number", optional = true, min = 0, max = 1 },
		},
		burst = 4,
		perSecond = 3,
		allow = alive,
		rateStrike = "swing_rate",
	},
	ShopBuy = {
		schema = { { type = "string", oneOf = ITEM_IDS } },
		burst = 3,
		perSecond = 2,
		allow = hasProfile,
		feature = "shop",
	},
	SetSetting = {
		schema = { { type = "string", oneOf = { "ReducedMotion", "LargeText" } }, "boolean" },
		burst = 4,
		perSecond = 2,
	},
	-- The design pass (m16): upgrade tiers, the rebuild, quest claims.
	Upgrade = {
		schema = { { type = "string", oneOf = { "Wrench", "DroneShield", "Rebuild" } } },
		burst = 3,
		perSecond = 2,
		allow = hasProfile,
		feature = "upgrades",
	},
	ClaimQuest = {
		schema = { { type = "string", maxLength = 40 } },
		burst = 4,
		perSecond = 2,
		allow = hasProfile,
		feature = "quests",
	},
	-- The exchange (Track C). A buy repeats the terms the buyer saw, so the
	-- ledger can refuse a listing that changed.
	ExchangeList = {
		schema = {
			{ type = "string", oneOf = Config.EXCHANGE_ITEMS },
			{ type = "number", integer = true, min = 1, max = ExchangeLedger.MAX_QTY },
			{ type = "number", integer = true, min = 1, max = ExchangeLedger.MAX_PRICE },
		},
		burst = 2,
		perSecond = 0.5,
		allow = hasProfile,
		feature = "exchange",
	},
	ExchangeBuy = {
		schema = {
			{ type = "string", maxLength = 20 },
			{ type = "string", oneOf = Config.EXCHANGE_ITEMS },
			{ type = "number", integer = true, min = 1, max = ExchangeLedger.MAX_QTY },
			{ type = "number", integer = true, min = 1, max = ExchangeLedger.MAX_PRICE },
		},
		burst = 2,
		perSecond = 0.5,
		allow = hasProfile,
		feature = "exchange",
	},
	-- A client asks for a fresh snapshot (at start, or after a gap): no arguments.
	StateSync = {
		schema = {},
		burst = 2,
		perSecond = 0.2,
	},
} :: { [string]: Rule }

-- Remotes the server fires and no client should (honeypots).
RemoteGuard.SERVER_ONLY = { "RoundState", "State", "Feedback", "ShopOpen", "HitConfirm", "SwingSeen", "Offer" }

local buckets: { [string]: TokenBucket.Keyed<Player> } = {}
local lastLog: { [Player]: { [string]: number } } = {}
local recent: { Rejection } = {}

local function bucketFor(name: string, rule: Rule): TokenBucket.Keyed<Player>
	local bucket = buckets[name]
	if bucket == nil then
		bucket = TokenBucket.keyed(rule.burst, rule.perSecond)
		buckets[name] = bucket
	end
	return bucket
end

local function reject(player: Player, name: string, reason: string, strike: ExploitWatch.Kind?)
	local now = os.clock()
	table.insert(recent, { at = now, remote = name, userId = player.UserId, reason = reason })
	if #recent > RECENT_LIMIT then
		table.remove(recent, 1)
	end
	local seen = lastLog[player]
	if seen == nil then
		seen = {}
		lastLog[player] = seen
	end
	if seen[name] == nil or now - seen[name] >= LOG_SECONDS then
		seen[name] = now
		print(string.format("[Guard] %s from %d rejected: %s", name, player.UserId, reason))
	end
	if strike ~= nil then
		RemoteGuard.strikes:Fire(player, strike)
	end
end

-- Checks one call. Returns false and a reason when the call must not
-- reach the handler. Exposed so the playtest can drive it without a
-- client.
function RemoteGuard.check(name: string, player: Player, args: { unknown }, count: number): (boolean, string?)
	local rule = RemoteGuard.RULES[name]
	if rule == nil then
		return false, "no rule for " .. name
	end
	if not bucketFor(name, rule):take(player, os.clock()) then
		reject(player, name, "rate", rule.rateStrike)
		return false, "rate"
	end
	local ok, reason = ArgSchema.check(rule.schema, args, count)
	if not ok then
		local why = "schema " .. ArgSchema.describe(rule.schema) .. ": " .. tostring(reason)
		reject(player, name, why, rule.schemaStrike)
		return false, why
	end
	local feature = rule.feature
	if feature ~= nil and not FlagService.enabled(feature) then
		reject(player, name, feature .. " is switched off", nil)
		-- Not a strike: the player did nothing wrong, so they hear why.
		Remotes.get("Feedback"):FireClient(player, "deny", LiveFlags.pausedMessage(feature))
		return false, "off"
	end
	local allow = rule.allow
	if allow ~= nil then
		local allowed, why = allow(player)
		if not allowed then
			reject(player, name, "permission: " .. tostring(why), nil)
			return false, "permission"
		end
	end
	return true, nil
end

-- Connects handler to a remote behind its rule. The handler only ever
-- sees calls that passed.
function RemoteGuard.connect(name: string, handler: (player: Player, ...unknown) -> ()): RBXScriptConnection
	if RemoteGuard.RULES[name] == nil then
		error("RemoteGuard: add a rule for " .. name .. " before connecting it", 2)
	end
	return Remotes.get(name).OnServerEvent:Connect(function(player: Player, ...: unknown)
		if RemoteGuard.check(name, player, { ... }, select("#", ...)) then
			handler(player, ...)
		end
	end)
end

-- The last rejections, oldest first.
function RemoteGuard.recent(): { Rejection }
	return table.clone(recent)
end

-- Registers what to forget when the player leaves: their buckets and
-- their log times.
local function onPlayerAdded(player: Player)
	PlayerScopes.For(player):Add(function()
		lastLog[player] = nil
		for _, bucket in buckets do
			bucket:forget(player)
		end
	end)
end

local started = false

function RemoteGuard.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	-- The honeypot: a remote with a name worth trying and no handler.
	Remotes.get("GrantCoins").OnServerEvent:Connect(function(player: Player)
		reject(player, "GrantCoins", "honeypot", "honeypot")
	end)
	-- Remotes only the server fires. A client firing one is not a client.
	for _, name in RemoteGuard.SERVER_ONLY do
		Remotes.get(name).OnServerEvent:Connect(function(player: Player)
			reject(player, name, "fired a server-only remote", "honeypot")
		end)
	end
end

return RemoteGuard
