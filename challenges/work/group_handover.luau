--!strict
--# selene: allow(unused_variable)

-- Starts from m14-ship.
-- Learner file. Three checks a team runs before and after it moves a game
-- into a Roblox group. Do not edit groups-ownership.luau.
--
-- The rules come from the Creator Hub docs on game ownership transfer, asset
-- privacy, groups and API keys. They are a checklist, not a copy of how
-- Roblox decides access: when a rule says "check", look at the game's
-- Configurations > Permissions page.

local Handover = {}

-- Granting any of these permissions needs two-step verification on.
Handover.TWO_STEP_PERMISSIONS = {
	"Manage roles",
	"Assign or remove roles from members",
	"Manage access to this group's resources",
	"Manage and spend group revenue",
	"Delete Data Stores for experiences",
}

-- An API key that is not used or updated for this long expires by itself.
Handover.AUTO_EXPIRE_SECONDS = 60 * 24 * 60 * 60

export type Owner = {
	kind: string, -- "user" or "group"
	id: number,
}

export type Asset = {
	name: string,
	-- "Animation", "Audio", "Mesh", "Image", "Decal", "Package",
	-- "Module" (a private ModuleScript required by id) or "BuiltIn"
	-- (an rbxasset:// file that ships with Roblox and has no owner)
	kind: string,
	owner: Owner?,
	openUse: boolean,
}

export type Role = {
	name: string,
	rank: number,
	permissions: { string },
}

export type ApiKey = {
	enabled: boolean,
	expiresAt: number?,
	lastActivityAt: number,
	groupKey: boolean,
	creatorHasAccess: boolean,
}

-- What to do with one asset when the game moves to newOwner:
--   "ok"     nothing: built in, already owned by newOwner, or an Open Use
--            Mesh, Image or Decal
--   "move"   re-own it under newOwner: an Animation, Package or Module
--            that newOwner does not own
--   "check"  everything else (Audio, a Restricted Mesh, Image or Decal):
--            confirm the game still has permission to use it
function Handover.action(asset: Asset, newOwner: Owner): string
	return "ok"
end

-- The names of the assets to move and to check, each list sorted A to Z.
function Handover.plan(assets: { Asset }, newOwner: Owner): { move: { string }, check: { string } }
	return { move = {}, check = {} }
end

-- True when any of these permissions needs two-step verification.
function Handover.needsTwoStep(permissions: { string }): boolean
	return false
end

-- Least privilege: the name of the role that has every permission in
-- needs and the fewest permissions in total. On a tie, the lower rank.
-- nil when no role has them all.
function Handover.smallestRole(roles: { Role }, needs: { string }): string?
	local first = roles[1]
	return if first then first.name else nil
end

-- The status the Creator Hub shows for an API key at time now (seconds).
-- Checked in this order:
--   "Disabled"      the Enable Key toggle is off
--   "Revoked"       a group key whose creator lost access to the group's keys
--   "Expired"       expiresAt is set and now has reached it
--   "Auto-Expired"  not used or updated for AUTO_EXPIRE_SECONDS or more
--   "Active"        otherwise
function Handover.keyStatus(key: ApiKey, now: number): string
	return "Active"
end

return Handover
