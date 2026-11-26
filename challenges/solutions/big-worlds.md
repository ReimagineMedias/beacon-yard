# Big worlds, Level 3: who receives a drone's updates

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/relevance.luau`. The check is `challenges/big-worlds.luau`; run it from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["big-worlds"]).run(nil)
```

The engine streams instances, but `FireAllClients` on your own stream reaches every player in every zone. The stock `recipients` does exactly that. The fix has three parts:

- **Zones.** Only players in the drone's zone or a zone linked to it. The links use the blockout shape from the `prototype-and-blockout` challenge, and they are undirected, so check both `a, b` and `b, a`.
- **Distance on the ground plan.** Height does not count: a player on a gantry above the drone still sees it.
- **Hysteresis.** Start at `ENTER_RANGE` (120 studs), keep until `LEAVE_RANGE` (140). With one number, a player standing on the edge would drop in and out of the set every update, and the drone would pop.

```lua
local Relevance = {}

Relevance.ENTER_RANGE = 120
Relevance.LEAVE_RANGE = 140

export type ZoneLink = { a: string, b: string, width: number }
export type Viewer = { id: number, position: Vector3, zone: string }
export type Entity = { position: Vector3, zone: string }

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
```

In `DroneService.sendSnapshots`, keep a set per drone, call `recipients` each send, and pack one packet per player with only the drones whose set contains that player. Fire it with `FireClient`.

Passes: `touch_same`, `touch_link`, `touch_reverse`, `touch_none`, `fresh_set`, `flat_distance`, `enter_needs_120`, `hysteresis_keep`, `leave_beyond_140`, `no_mutation`, `zone_blocks`, `empty`.
