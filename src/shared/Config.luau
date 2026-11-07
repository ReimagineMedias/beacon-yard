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
	DATASTORE_NAME = "BeaconYard_v1",
	SOUNDS = {
		coin = "rbxasset://sounds/electronicpingshort.wav",
		swing = "rbxasset://sounds/snap.wav",
		hit = "rbxasset://sounds/hit.wav",
		buy = "rbxasset://sounds/switch.wav",
		start = "rbxasset://sounds/victory.wav",
		hurt = "rbxasset://sounds/uuhhh.mp3",
		deny = "rbxasset://sounds/button.wav",
	},
}

return Config
