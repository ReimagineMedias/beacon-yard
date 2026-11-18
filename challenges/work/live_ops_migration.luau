--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the live-ops migration chain.
-- A saved profile carries a version. A record with no version is version 1.
--   v1: { coins }
--   v2: adds speedOwned = false
--   v3: moves speedOwned into passes = { speed = <that boolean> }
-- upgrade runs the steps in order, v1 to v2 then v2 to v3, until the record
-- is version 3. It returns a new table and leaves the argument alone. A
-- record that is already version 3 (or newer) comes back unchanged. Fields
-- this chain does not know, such as an old "nickname", must survive.
-- Do not edit challenges/live-ops-migration.luau.

local Migration = {}

export type Profile = { [string]: unknown }

function Migration.upgrade(profile: Profile): Profile
	return profile
end

return Migration
