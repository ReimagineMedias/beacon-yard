--!strict

-- One module owns every gameplay number, so the server and the client
-- cannot drift apart. A price, a timer or a coin value changed here is
-- the value every other script reads. Ids that belong to a Roblox account
-- are not gameplay numbers; they live in Ids.luau. The sounds are built-in
-- files that ship with Studio, so they need no id.

local Config = {
	ROUND_SECONDS = 40,
	COOLDOWN_SECONDS = 8,
	COIN_VALUE = 5,
	COIN_RESPAWN_SECONDS = 4,
	SURVIVAL_BONUS = 10,
	DRONE_SPEED = 12,
	DRONE_DAMAGE = 15,
	DRONE_HIT_COOLDOWN = 1,
	DRONE_MAX_HEALTH = 100,
	WRENCH_DAMAGE = 34,
	WRENCH_RANGE = 14,
	STUN_SECONDS = 1.6,
	WALK_SPEED = 16,
	BOOST_SPEED = 24,
	SPEED_PRICE = 25,
	SHIELD_PRICE = 40,
	COIN_PACK_COINS = 50,
	-- The scrap crawler (m08): a ground NPC that paths around the scrap
	-- stacks. Distances are studs, times are seconds.
	CRAWLER_SPEED = 11,
	CRAWLER_DAMAGE = 10,
	CRAWLER_MAX_HEALTH = 68,
	CRAWLER_HIT_COOLDOWN = 1.2,
	CRAWLER_STUN_SECONDS = 1.2,
	CRAWLER_RESPAWN_SECONDS = 6,
	CRAWLER_BOUNTY = 8,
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
	-- Feel. The swing spark waits for the animation's Impact marker. With
	-- no animation id it plays this many seconds after the input instead.
	SWING_IMPACT_FALLBACK_SECONDS = 0.12,
	WRENCH_IMPACT_MARKER = "Impact",
	UI_TWEEN_SECONDS = 0.18,
	LARGE_TEXT_SCALE = 1.3,
	SFX_VOLUME = 0.7,
	SFX_PITCH_SPREAD = 0.08,
	VFX_COIN_SPARKS = 14,
	VFX_HIT_SPARKS = 18,
	VFX_IMPACT_SPARKS = 10,
	-- Reduced motion keeps this share of every particle burst.
	VFX_REDUCED_SHARE = 0.3,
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
	},
}

return Config
