# Custom character controllers level 3: a server movement check

Starts from `m06-drone-wrench`.

The check is `challenges/custom-character-controllers.luau`. It is not part of the default suite. You edit `challenges/work/move_check.luau`. It reads `Config` and the learner file only, so it runs from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["custom-character-controllers"]).run(nil)
```

The cases use the real speeds: `Config.WALK_SPEED` is 16 and `Config.BOOST_SPEED` is 24.

- A second of walking at 16 passes. 24 studs in a second at walk speed fails; at boost speed it passes.
- A straight 60-stud fall passes, because only horizontal distance counts. The stock file measures the full distance and rejects it.
- Half a stud of jitter with no time passed passes. That is the 2-stud slack. The stock file rejects it.
- 200 studs in a tenth of a second fails. NaN and infinite positions fail.

## Sketch

`work/move_check.luau`

```lua
local MoveCheck = {}

MoveCheck.TOLERANCE = 1.25
MoveCheck.SLACK_STUDS = 2

local function finite(v: Vector3): boolean
	for _, n in { v.X, v.Y, v.Z } do
		if n ~= n or n == math.huge or n == -math.huge then
			return false
		end
	end
	return true
end

function MoveCheck.isPlausible(fromPos: Vector3, toPos: Vector3, dt: number, walkSpeed: number): boolean
	if not finite(fromPos) or not finite(toPos) then
		return false
	end
	local flat = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	local allowed = walkSpeed * math.max(dt, 0) * MoveCheck.TOLERANCE + MoveCheck.SLACK_STUDS
	return flat.Magnitude <= allowed
end

return MoveCheck
```

The allowance is `walkSpeed * dt * 1.25 + 2`. At walk speed over one second that is 22 studs, so 24 fails. A real server samples `HumanoidRootPart.Position` on Heartbeat, calls this with the time between samples and the speed `DataService.applySpeed` set, and pulls a player back (or flags them) after several failures in a row, not after one. Ping spikes make single failures normal.
