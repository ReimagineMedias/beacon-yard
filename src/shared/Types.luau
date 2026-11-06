--!strict

-- These types are the shared language for data that crosses the network.
-- The server is the authority, but both sides name the same payloads the
-- same way. A payload that is not one of these unions is a mistake the
-- type checker can catch before Play.

export type RoundPhase = "Idle" | "Active" | "Cooldown"

export type FeedbackKind = "coin" | "swing" | "hit" | "start" | "hurt" | "toast"

return {}
