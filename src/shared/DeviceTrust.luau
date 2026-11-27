--!strict

-- Which features a device trust level may use. Roblox checks each joining
-- player's device and reports a Player.DeviceTrustLevel: Pending (still
-- checking, and always in Studio), Unknown (a platform Roblox cannot check
-- yet), None (failed), Standard or Full. Roblox takes no action on it; the
-- game decides. This table is that decision, as data, and pure so a spec
-- can read it. DeviceTrustService applies it to a real player.
--
-- The policy follows the recommended policies by genre in Roblox's device
-- trust guide. Unknown is not untrusted: Windows, macOS, iOS and the
-- consoles report Unknown until Roblox can check them, so trading, which
-- only needs the device not to have failed, stays open to Unknown. A best
-- score on the shared leaderboard is a ranking everyone sees, so it needs a
-- device Roblox has verified (Standard or Full), like the guide's racing
-- leaderboards and ranked play. None (failed, or the web browser) gets
-- neither. Pending is never enough for a sensitive feature, because the
-- check may not finish.

export type Level = "Pending" | "Unknown" | "None" | "Standard" | "Full"

local DeviceTrust = {}

DeviceTrust.POLICY = {
	-- A best score on the shared leaderboard: verified devices only.
	leaderboard = { Standard = true, Full = true },
	-- Anything a player trades with another player (none yet): any device
	-- that has not failed the check.
	trading = { Unknown = true, Standard = true, Full = true },
} :: { [string]: { [string]: boolean } }

-- True when a device at trustLevel may use feature. An unknown feature
-- is refused, so a typo fails closed.
function DeviceTrust.allowFeature(trustLevel: string, feature: string): boolean
	local allowed = DeviceTrust.POLICY[feature]
	return allowed ~= nil and allowed[trustLevel] == true
end

return DeviceTrust
