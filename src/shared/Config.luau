--!strict

-- One module owns every gameplay number, so the server and the client
-- cannot drift apart. A price, a timer or a coin value changed here is
-- the value every other script reads. Ids that belong to a Roblox account
-- are not gameplay numbers; they live in Ids.luau. The sounds are built-in
-- files that ship with Studio, so they need no id.
--
-- From m15 the content numbers (prices, enemy stats, rewards) live in the
-- JSON files in Shared/data, which designers edit and CI checks.
-- Config still has the same keys, so every script reads them the same
-- way; only their source moved. Tuning, timers and plumbing stay here.

local Content = require(script.Parent.Content)
local ContentRules = require(script.Parent.ContentRules)
local SeasonPlan = require(script.Parent.SeasonPlan)
local ShopLabels = require(script.Parent.ShopLabels)

local drone = Content.enemy("Drone")
local crawler = Content.enemy("Crawler")

local Config = {
	ROUND_SECONDS = 40,
	COOLDOWN_SECONDS = 8,
	-- The wave counter goes back to 1 when no drill has started for this
	-- long, or the server empties (RoundService).
	WAVE_IDLE_RESET_SECONDS = 600,
	COIN_VALUE = Content.reward("CoinPickup").coins,
	COIN_RESPAWN_SECONDS = 4,
	SURVIVAL_BONUS = Content.reward("SurvivalBonus").coins,
	-- What each of the two pullers gets for a co-op beacon repair (m16).
	CREW_BONUS = Content.reward("BeaconRepair").coins,
	DRONE_SPEED = drone.speed,
	DRONE_DAMAGE = drone.damage,
	DRONE_HIT_COOLDOWN = drone.hitCooldown,
	DRONE_MAX_HEALTH = drone.maxHealth,
	WRENCH_DAMAGE = 34,
	WRENCH_RANGE = 14,
	STUN_SECONDS = 1.6,
	WALK_SPEED = 16,
	BOOST_SPEED = 24,
	SPEED_PRICE = Content.price("Speed"),
	SHIELD_PRICE = Content.price("Shield"),
	COIN_PACK_COINS = Content.reward("CoinPack").coins,
	-- The scrap crawler (m08): a ground NPC that paths around the scrap
	-- stacks. Distances are studs, times are seconds.
	CRAWLER_SPEED = crawler.speed,
	CRAWLER_DAMAGE = crawler.damage,
	CRAWLER_MAX_HEALTH = crawler.maxHealth,
	CRAWLER_HIT_COOLDOWN = crawler.hitCooldown,
	CRAWLER_STUN_SECONDS = 1.2,
	CRAWLER_RESPAWN_SECONDS = 6,
	CRAWLER_BOUNTY = crawler.bounty,
	CRAWLER_ATTACK_RANGE = 4,
	CRAWLER_SIGHT_RANGE = 40,
	CRAWLER_REPATH_DISTANCE = 6,
	CRAWLER_MIN_REPATH_SECONDS = 0.5,
	CRAWLER_RETRY_SECONDS = 1,
	CRAWLER_REACH = 3,
	CRAWLER_STUCK_SECONDS = 2,
	CRAWLER_TICK_SECONDS = 0.1,
	-- The Scrap Rush event (m14). The flag itself lives in Experience
	-- Configs; these are the limits no config value may pass.
	EVENT_DEFAULT_MULTIPLIER = 2,
	EVENT_MAX_MULTIPLIER = 5,
	-- Two places (m11): the lobby queue, the match and the leaderboard.
	MATCH_SIZE = 2,
	MATCH_WAIT_SECONDS = 20,
	MATCH_TICK_SECONDS = 5,
	MATCH_TOPIC = "BeaconMatch",
	MATCH_JOIN_WAIT_SECONDS = 30,
	MATCH_RETURN_SECONDS = 6,
	QUEUE_NAME = "BeaconMatchQueue",
	QUEUE_HIDE_SECONDS = 10,
	QUEUE_ITEM_SECONDS = 120,
	LEADERBOARD_STORE_NAME = "BeaconYard_BestMatch",
	LEADERBOARD_SIZE = 10,
	LEADERBOARD_REFRESH_SECONDS = 60,
	-- Walk speed the Speed Pass adds on top of WALK_SPEED or BOOST_SPEED.
	PASS_SPEED_BONUS = 4,
	-- ProfileStore keeps player profiles here from m10, with the recent
	-- purchase ids. The m09 records and the old r_ receipt rows stay in
	-- DATASTORE_NAME.
	PROFILE_STORE_NAME = "BeaconYard_v2",
	DATASTORE_NAME = "BeaconYard_v1",
	-- Profile patches (m17): coin repairs stored per player, applied when
	-- the profile next loads. The key is u_<userId>, the value a list.
	PATCH_STORE_NAME = "BeaconYard_Patches",
	-- Feel. Sparks come only from a confirmed hit (HitConfirm), never from
	-- a swing, so a miss has no sparks.
	UI_TWEEN_SECONDS = 0.18,
	LARGE_TEXT_SCALE = 1.3,
	SFX_VOLUME = 0.7,
	SFX_PITCH_SPREAD = 0.08,
	VFX_COIN_SPARKS = 14,
	VFX_HIT_SPARKS = 18,
	-- Reduced motion keeps this share of every particle burst.
	VFX_REDUCED_SHARE = 0.3,
	-- Network budget per player, bytes per second, by system (m15).
	-- NetMeter compares each system's measured rate with these.
	NET_BUDGETS = {
		DroneStream = 400,
		PlayerState = 200,
		Feedback = 200,
		RoundState = 50,
	} :: { [string]: number },
	-- The drone reaches clients as a packed snapshot (DronePacket)
	-- DRONE_STREAM_HZ times a second, only to players Relevance picks.
	DRONE_STREAM_HZ = 10,
	-- Clients draw the drone this many seconds in the past, so there is
	-- almost always a packet on each side of the moment they draw.
	DRONE_INTERP_DELAY = 0.1,
	-- Strikes (m15). Every strike is logged and shared; only with
	-- STRIKES_ENFORCE true does a verdict kick or ban. Turn it on after a
	-- rule has watched real traffic without false positives.
	STRIKES_ENFORCE = false,
	STRIKE_STORE_NAME = "BeaconYard_Strikes",
	STRIKE_TOPIC = "ExploitStrikes",
	STRIKE_SAVE_SECONDS = 30,
	-- The exchange (Track C): the listings store, the sellers' mailbox
	-- store, the MessagingService topic that tells a seller's server about
	-- a sale, and the items players may list.
	EXCHANGE_STORE_NAME = "BeaconYard_Exchange",
	EXCHANGE_MAIL_NAME = "BeaconYard_ExchangeMail",
	EXCHANGE_TOPIC = "ExchangeSold",
	EXCHANGE_ITEMS = { "Scrap", "Gear" } :: { string },
	-- Milliseconds per server frame each system may use under load
	-- (LoadHarness, m15). A 60 Hz frame is 16.7 ms for everything.
	FRAME_BUDGETS_MS = {
		Frame = 16.7,
		CrawlerService = 3,
		BotMovement = 0.5,
		PlayerState = 1,
		["RemoteGuard+Swing"] = 1,
		DroneStream = 0.5,
	} :: { [string]: number },
	-- The live season (m17): how often SeasonService checks the calendar,
	-- and the launch metrics feed's MemoryStore sorted map, how often each
	-- server writes its snapshot, and how long a snapshot lives.
	SEASON_TICK_SECONDS = 30,
	-- The tier track's season id (a profile's track resets when this changes) and the
	-- season XP each game event earns while that season's switch is on.
	SEASON_ID = "s01",
	SEASON_XP = {
		coin = 2,
		drill_survived = 20,
		crawler_down = 5,
		drone_down = 15,
		repair = 25,
	} :: { [string]: number },
	-- Roblox in-game experiments run 14 to 60 days, and a season holds at
	-- least one (SeasonPlan checks experiments.json against season.json).
	MIN_EXPERIMENT_DAYS = SeasonPlan.MIN_EXPERIMENT_DAYS,
	MAX_EXPERIMENT_DAYS = SeasonPlan.MAX_EXPERIMENT_DAYS,
	MIN_SEASON_DAYS = SeasonPlan.MIN_SEASON_DAYS,
	METRICS_MAP = "BeaconLaunchMetrics",
	METRICS_SECONDS = 60,
	METRICS_TTL_SECONDS = 180,
	-- Wrench upkeep (m16): after WRENCH_REPAIR_EVERY drills the wrench is
	-- worn and its upgrade damage stops until the player pays
	-- WRENCH_REPAIR_COST (the Repair row of items.json) at the shop.
	WRENCH_REPAIR_COST = Content.price("Repair"),
	WRENCH_REPAIR_EVERY = 5,
	-- A coin grant this large or larger gets an EconomyAudit record.
	AUDIT_GRANT_THRESHOLD = 50,
	-- Drone rotor spin, in radians per second (m13).
	ROTOR_SPIN_SPEED = 40,
	ROTOR_STUNNED_SPEED = 3,
	ROTOR_REDUCED_SPEED = 8,
	-- Built-in files that ship in Studio's content/sounds folder, so they
	-- need no id. Each kind has a file, a base pitch and a volume.
	SOUNDS = {
		coin = { file = "rbxasset://sounds/volume_slider.ogg", pitch = 1.6, volume = 0.8 },
		swing = { file = "rbxasset://sounds/action_jump.mp3", pitch = 1.5, volume = 0.5 },
		hit = { file = "rbxasset://sounds/action_jump_land.mp3", pitch = 0.8, volume = 0.9 },
		buy = { file = "rbxasset://sounds/volume_slider.ogg", pitch = 1.2, volume = 0.9 },
		start = { file = "rbxasset://sounds/impact_explosion_03.mp3", pitch = 0.7, volume = 0.5 },
		hurt = { file = "rbxasset://sounds/ouch.ogg", pitch = 1, volume = 0.7 },
		deny = { file = "rbxasset://sounds/volume_slider.ogg", pitch = 0.6, volume = 0.7 },
		-- The metal layer of a confirmed hit (m16), on top of "hit".
		clang = { file = "rbxasset://sounds/impact_explosion_03.mp3", pitch = 2.4, volume = 0.35 },
	},
	-- The Robux offer arm (m16 audit). Off: OfferService offers the Shield
	-- for coins only. The monetization lesson's advice is to ship the Shield
	-- arm first, measure it, then turn the Robux (Coin Pack) arm on.
	OFFER_ROBUX_ARM = false,
	-- The wrench swing without an uploaded animation (m16 audit): seconds
	-- for the wind-up, the strike and the return, and the arc in degrees
	-- (a smaller one under Reduced motion). CombatClient turns Tool.Grip.
	SWING_PROCEDURAL_WINDUP = 0.08,
	SWING_PROCEDURAL_STRIKE = 0.12,
	SWING_PROCEDURAL_RETURN = 0.15,
	SWING_PROCEDURAL_ARC_DEGREES = 70,
	SWING_PROCEDURAL_REDUCED_ARC_DEGREES = 18,
}

-- items.json and enemies.json are checked by ContentRules here, because
-- the wrench damage is a Config number. CI runs the same rules
-- (`lune run scripts/check-data`), so a broken row stops here only when
-- someone skipped CI. ShopLabels holds the same keys as Strings.csv.
do
	local strings: { [string]: boolean } = {}
	for key in ShopLabels.source() do
		strings[key] = true
	end
	local files = Content.files()
	local problems = ContentRules.validate(
		({ items = files.items, enemies = files.enemies } :: unknown) :: ContentRules.Content,
		strings,
		Config.WRENCH_DAMAGE
	)
	if #problems > 0 then
		error("[Config] items.json or enemies.json is not valid:\n  " .. table.concat(problems, "\n  "), 0)
	end
end

return Config
