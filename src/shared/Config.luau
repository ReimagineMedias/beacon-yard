--!strict

-- One module owns every gameplay number, so the server and the client
-- cannot drift apart. A price, a timer or a coin value changed here is
-- the value every other script reads. Ids that belong to a Roblox account
-- are not gameplay numbers; they live in Ids.luau.

local Config = {
	ROUND_SECONDS = 40,
	COOLDOWN_SECONDS = 8,
	COIN_VALUE = 5,
	COIN_RESPAWN_SECONDS = 4,
	SURVIVAL_BONUS = 10,
}

return Config
