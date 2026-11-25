# Stun retreat reference

Starts from `m06-drone-wrench`.

Keep `touchNearby` after the move. Add a retreat that uses the same hover height and the same speed, pointed away from the nearest living root.

```lua
local function retreatDrone(drone: Drone, dt: number)
	local root = drone.root
	local pos = Vector3.new(root.Position.X, HOVER_Y, root.Position.Z)
	local rotation = root.CFrame.Rotation
	local target = nearestLivingRoot(root.Position)
	if target then
		local away = Vector3.new(pos.X - target.Position.X, 0, pos.Z - target.Position.Z)
		if away.Magnitude > 0.05 then
			local direction = away.Unit
			local travel = Config.DRONE_SPEED * dt
			pos += direction * travel
			rotation = CFrame.lookAt(Vector3.zero, direction).Rotation
		end
	end
	drone.model:PivotTo(CFrame.new(pos) * rotation)
end
```

Inside `stepDrone`:

```lua
local stunned = isStunned(drone.root)
paint(drone, stunned)
if stunned then
	retreatDrone(drone, dt)
else
	moveDrone(drone, dt)
end
touchNearby(drone)
```

`stun` already sets `StunnedUntil`. You do not need a new attribute. The root stays anchored. Damage stays a distance check.

Run `challenges/drone.luau` from the server command bar with `game.ServerScriptService.RunGameTests:Invoke("drone", "drone-retreat")` so `DroneService.damage(1)` hits the live drone. The test puts you 10 studs out, applies that 1 damage to start the stun, and expects the root to move away. After `StunnedUntil` passes, it expects the drone to close distance again.

## The suite's wrench_kill

The retreat breaks `wrench_kill` in `tests/init.luau`. That test swings three times, 0.45 seconds apart, from wherever the character is already standing. The first hit starts the 1.6 second stun. The drone then moves away at `DRONE_SPEED` 12. The third swing is past `WRENCH_RANGE` 14. Health stays 32 and the parent stays Drone. The log reads 100, 66, 32, 32.

The old test described a drone that stands still while stunned. The new behaviour moves. You update the test so it follows the drone, and you keep the health checks.

In the `wrench_kill` loop, replace the body that starts at `local readings` with this. `place` is already in the file. The offset is the same 8 studs `drone_damage` uses, inside the wrench range and outside the 3.4 stud touch radius.

```lua
			local readings = { healthOf(swingRoot) }
			for _ = 1, 3 do
				place(player, CFrame.new(swingRoot.Position + Vector3.new(8, 1.5, 0)))
				local liveHead = player.Character and player.Character:FindFirstChild("Head")
				if liveHead == nil or not liveHead:IsA("BasePart") then
					fail("wrench_kill", "no head after place")
					break
				end
				local origin = liveHead.Position
				local aim = swingRoot.Position - origin
				CombatService.trySwing(player, origin, aim)
				task.wait(0.45)
				if swingRoot.Parent then
					table.insert(readings, healthOf(swingRoot))
				else
					table.insert(readings, -1)
					break
				end
			end
```

Leave the `expect` that wants readings 100, 66, and 32, and a nil parent. Each swing now starts 8 studs from the current root, so the third hit still kills.

Stock does not retreat during stun, so the same `place` still lands all three hits and the drone still dies. The suite stays green without this chapter's drone change, and it stays green with it. Requiring the drone to stand still would make the new retreat fail the suite on purpose. Following the target is the update that matches both.
