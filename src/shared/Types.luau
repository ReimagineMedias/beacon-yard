--!strict

-- These types are the shared language for data that crosses the network.
-- The server is the authority, but both sides name phases, profiles,
-- shop items, and feedback the same way. A payload that is not one of
-- these unions is a mistake the type checker can catch before Play.

export type RoundPhase = "Idle" | "Active" | "Cooldown"

export type Profile = {
	coins: number,
	speedOwned: boolean,
}

export type ShopItem = "Speed" | "Shield" | "CoinPack" | "SpeedPass"

export type SettingName = "ReducedMotion" | "LargeText"

export type FeedbackKind = "coin" | "swing" | "hit" | "buy" | "start" | "hurt" | "deny" | "toast" | "announce"

return {}
