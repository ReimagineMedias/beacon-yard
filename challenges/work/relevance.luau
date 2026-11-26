--!strict

-- Starts from m14-ship.
-- Learner file for the big worlds challenge. The engine streams instances
-- to each player by distance, but your own remotes are not streamed:
-- FireAllClients sends every drone snapshot to every player in every zone.
-- This module decides which players should receive one entity's updates.
--
-- Zones and links use the same shape as the blockout data from the
-- prototype-and-blockout challenge: WestApron, CentralYard and NorthVault,
-- with undirected links { a, b, width }.
--
-- Rules for recipients:
--   * Only players in the entity's zone or a zone linked to it.
--   * Flat distance (ignore height) of at most ENTER_RANGE to start
--     receiving, and at most LEAVE_RANGE to keep receiving once in the set
--     (hysteresis, so a player on the edge does not flicker in and out).
--   * Return a new set; never change `current`.
--
-- Do not edit big-worlds.luau.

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
	return true
end

-- The set of viewer ids that should receive this entity's updates.
-- current is the set from the last update. The stock version sends to
-- everyone, which is what FireAllClients does today.
function Relevance.recipients(
	entity: Entity,
	viewers: { Viewer },
	links: { ZoneLink },
	current: { [number]: boolean }
): { [number]: boolean }
	local result: { [number]: boolean } = {}
	for _, viewer in viewers do
		result[viewer.id] = true
	end
	return result
end

return Relevance
