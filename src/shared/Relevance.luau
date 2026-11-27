--!strict

-- Interest management means sending a player only what is near them. The
-- engine streams instances by distance, but our own remotes are not
-- streamed: FireAllClients would send every drone snapshot to every player
-- in every zone. This module decides which players receive one entity's
-- updates.
--
-- Zones are names, and links join two of them with an undirected link
-- { a, b, width }. The yard is one zone, CentralYard, so the game passes
-- no links: every viewer and every drone is in the same zone.
--
-- Rules for recipients:
--   * Only players in the entity's zone or a zone linked to it.
--   * Flat distance (height ignored) of at most ENTER_RANGE to start
--     receiving, and at most LEAVE_RANGE to keep receiving once in the set
--     (hysteresis, so a player on the edge does not flicker in and out).
--   * Return a new set; never change `current`.
--
-- This is the finished big worlds challenge module, used by DroneService.

local Relevance = {}

Relevance.ENTER_RANGE = 120
Relevance.LEAVE_RANGE = 140

export type ZoneLink = {
	a: string,
	b: string,
	width: number,
}

export type Viewer = {
	id: number,
	position: Vector3,
	zone: string,
}

export type Entity = {
	position: Vector3,
	zone: string,
}

-- True when a and b are the same zone, or a link joins them in either
-- direction.
function Relevance.zonesTouch(links: { ZoneLink }, a: string, b: string): boolean
	if a == b then
		return true
	end
	for _, link in links do
		if (link.a == a and link.b == b) or (link.a == b and link.b == a) then
			return true
		end
	end
	return false
end

local function flatDistance(p: Vector3, q: Vector3): number
	local dx, dz = p.X - q.X, p.Z - q.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- The set of viewer ids that should receive this entity's updates.
-- current is the set from the last update.
function Relevance.recipients(
	entity: Entity,
	viewers: { Viewer },
	links: { ZoneLink },
	current: { [number]: boolean }
): { [number]: boolean }
	local result: { [number]: boolean } = {}
	for _, viewer in viewers do
		if Relevance.zonesTouch(links, entity.zone, viewer.zone) then
			local distance = flatDistance(entity.position, viewer.position)
			local limit = if current[viewer.id] then Relevance.LEAVE_RANGE else Relevance.ENTER_RANGE
			if distance <= limit then
				result[viewer.id] = true
			end
		end
	end
	return result
end

return Relevance
