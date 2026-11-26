# Prototype and blockout challenge solution

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/blockout_check.luau`.

```lua
function BlockoutCheck.segmentHitsBox(ax: number, az: number, bx: number, bz: number, box: Obstacle): boolean
	local dx = bx - ax
	local dz = bz - az
	local tMin, tMax = 0, 1

	local function clip(p: number, q: number): boolean
		if p == 0 then
			return q >= 0
		end
		local r = q / p
		if p < 0 then
			if r > tMax then
				return false
			end
			if r > tMin then
				tMin = r
			end
		else
			if r < tMin then
				return false
			end
			if r < tMax then
				tMax = r
			end
		end
		return true
	end

	if not clip(-dx, ax - box.minX) then
		return false
	end
	if not clip(dx, box.maxX - ax) then
		return false
	end
	if not clip(-dz, az - box.minZ) then
		return false
	end
	if not clip(dz, box.maxZ - az) then
		return false
	end
	return true
end

function BlockoutCheck.hasSightline(ax: number, az: number, bx: number, bz: number, obstacles: { Obstacle }): boolean
	for _, box in obstacles do
		if box.height > BlockoutCheck.EYE_HEIGHT and BlockoutCheck.segmentHitsBox(ax, az, bx, bz, box) then
			return false
		end
	end
	return true
end

function BlockoutCheck.isWalkableChoke(widthStuds: number, playerRadius: number): boolean
	return widthStuds >= playerRadius * 4
end

function BlockoutCheck.allZonesReachable(zones: { string }, links: { ZoneLink }, startId: string): boolean
	if table.find(zones, startId) == nil then
		return false
	end
	local adj: { [string]: { string } } = {}
	for _, id in zones do
		adj[id] = {}
	end
	for _, link in links do
		if adj[link.a] ~= nil and adj[link.b] ~= nil then
			table.insert(adj[link.a], link.b)
			table.insert(adj[link.b], link.a)
		end
	end
	local visited: { [string]: boolean } = { [startId] = true }
	local queue = { startId }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		for _, neighbor in adj[current] do
			if not visited[neighbor] then
				visited[neighbor] = true
				table.insert(queue, neighbor)
			end
		end
	end
	for _, id in zones do
		if not visited[id] then
			return false
		end
	end
	return true
end

function BlockoutCheck.validateBlockout(layout: BlockoutLayout): ValidationResult
	local reasons: { string } = {}
	if
		not BlockoutCheck.hasSightline(
			layout.spawnX,
			layout.spawnZ,
			layout.beaconX,
			layout.beaconZ,
			layout.obstacles
		)
	then
		table.insert(reasons, "blocked-sightline")
	end
	for _, link in layout.links do
		if not BlockoutCheck.isWalkableChoke(link.width, layout.playerRadius) then
			table.insert(reasons, "narrow-choke")
			break
		end
	end
	if not BlockoutCheck.allZonesReachable(layout.zones, layout.links, layout.startZone) then
		table.insert(reasons, "unreachable-zone")
	end
	if #layout.zones >= 3 and #layout.links < #layout.zones then
		table.insert(reasons, "no-kiting-loop")
	end
	return { ok = #reasons == 0, reasons = reasons }
end
```

`segmentHitsBox` uses Liang-Barsky slab clipping in 2D (`X` and `Z`). Clipping against all four boundaries catches both segments that pass through a box and segments that start or end inside one.

`hasSightline` skips obstacles whose `height <= EYE_HEIGHT` (`4.5` studs), matching Beacon Yard's `4`-stud `ScrapStack1` that players can look over toward the beacon crystal.

`validateBlockout` reports every failing rule at once so level designers can fix blocked sightlines, tight choke points, disconnected zones and missing kiting loops in a single pass.

```lua
game.ServerScriptService.RunGameTests:Invoke("prototype-and-blockout", "prototype-and-blockout-rules")
```

Passes: `segment_hits_blocker`, `segment_misses_off_axis`, `sightline_clear_over_low_cover`, `sightline_blocked_by_tall_wall`, `choke_pass_8`, `choke_reject_5`, `reachable_all`, `reachable_isolated`, `validate_good_layout`, `validate_catches_all_four`.
