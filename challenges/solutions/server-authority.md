# Server authority, Level 3: a rewind buffer for wrench hits

Starts from `m14-ship`.

Show this after you have tried. Edit only `challenges/work/rewind_buffer.luau`. The check is `challenges/server-authority.luau`; run it from the command bar in Edit or Play:

```lua
require(game.ReplicatedStorage.GameTests.challenges["server-authority"]).run(nil)
```

What the stock file gets wrong:

- `push` keeps every sample. At 60 samples a second that is 3,600 a minute for each target.
- `at` always answers the newest position, which is exactly the lag problem: the player aimed at where the drone was 0.225 s ago.
- `rewindTime` believes the client. A cheater could claim a time two seconds back and hit a drone that has long since moved, or send NaN.
- `rayHitsSphere` only checks the far end of the swing, so a drone in the middle of the swing is missed.

The lag case uses the game's numbers. A 250 ms round trip is 125 ms each way, and the network budget lesson draws the drone 0.1 s behind, so the player saw it 0.225 s in the past. At `DRONE_SPEED = 12` that is 2.7 studs. The swing misses the drone where it is now and hits it where it was.

```lua
local RewindBuffer = {}

RewindBuffer.HISTORY_SECONDS = 1
RewindBuffer.MAX_REWIND = 0.5

export type Sample = { t: number, position: Vector3 }
export type History = { samples: { Sample } }

function RewindBuffer.new(): History
	return { samples = {} }
end

function RewindBuffer.push(history: History, t: number, position: Vector3)
	local samples = history.samples
	table.insert(samples, { t = t, position = position })
	local oldest = t - RewindBuffer.HISTORY_SECONDS
	local drop = 0
	for _, sample in samples do
		if sample.t >= oldest then
			break
		end
		drop += 1
	end
	for _ = 1, drop do
		table.remove(samples, 1)
	end
end

function RewindBuffer.at(history: History, t: number): Vector3?
	local samples = history.samples
	local first, last = samples[1], samples[#samples]
	if first == nil then
		return nil
	end
	if t <= first.t then
		return first.position
	end
	if t >= last.t then
		return last.position
	end
	for i = 1, #samples - 1 do
		local a, b = samples[i], samples[i + 1]
		if t >= a.t and t <= b.t then
			local alpha = (t - a.t) / (b.t - a.t)
			return a.position + (b.position - a.position) * alpha
		end
	end
	return last.position
end

function RewindBuffer.rewindTime(now: number, claimed: unknown): number
	if typeof(claimed) ~= "number" or claimed ~= claimed or math.abs(claimed) == math.huge then
		return now
	end
	return math.clamp(claimed, now - RewindBuffer.MAX_REWIND, now)
end

function RewindBuffer.rayHitsSphere(origin: Vector3, offset: Vector3, center: Vector3, radius: number): boolean
	local lengthSquared = offset:Dot(offset)
	if lengthSquared == 0 then
		return (center - origin).Magnitude <= radius
	end
	local s = math.clamp((center - origin):Dot(offset) / lengthSquared, 0, 1)
	local closest = origin + offset * s
	return (center - closest).Magnitude <= radius
end

return RewindBuffer
```

`rayHitsSphere` projects the centre onto the swing: `s` is how far along the swing the closest point is, clamped to the swing itself, so a drone behind the player or past the wrench's reach is not hit.

Passes: `at_between`, `at_exact`, `at_newest`, `at_trimmed`, `at_empty`, `bounded`, `rewind_inside`, `rewind_clamped`, `rewind_future`, `rewind_nan`, `rewind_type`, `rewind_inf`, `ray_hit`, `ray_mid_offset`, `ray_too_far`, `ray_side`, `ray_behind`, `lag_now_misses`, `lag_rewound_hits`.
