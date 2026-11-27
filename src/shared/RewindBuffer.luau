--!strict

-- Lag compensation asks "where was the target when the player saw it?".
-- A player at 250 ms of lag sees the drone where it was a moment ago, so a
-- swing that looked perfect on their screen misses the drone's position on
-- the server now. The server keeps a short history of positions for each
-- target and judges the swing against where the target was at the time the
-- player saw it, never further back than MAX_REWIND.
--
-- This is the finished server authority challenge module, used by
-- DroneService (the histories) and CombatService (the swing test). Time is
-- always passed in, so the module is pure.

local RewindBuffer = {}

-- Keep this many seconds of samples, counted back from the newest one.
RewindBuffer.HISTORY_SECONDS = 1
-- Never judge a swing further back than this, whatever the client claims.
RewindBuffer.MAX_REWIND = 0.5

export type Sample = {
	t: number,
	position: Vector3,
}

export type History = {
	samples: { Sample },
}

function RewindBuffer.new(): History
	return { samples = {} }
end

-- Adds a sample. Samples arrive in time order. Samples older than the
-- newest time minus HISTORY_SECONDS are dropped, so the history never grows
-- without limit.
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

-- Where the target was at time t: blend the two samples around t. Before
-- the oldest sample, the oldest; after the newest, the newest. nil when
-- there are no samples.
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

-- The time to judge a swing at. The client claims the server time it was
-- looking at. Never later than now, never earlier than now - MAX_REWIND,
-- and now itself when the claim is not a finite number.
function RewindBuffer.rewindTime(now: number, claimed: unknown): number
	if typeof(claimed) ~= "number" or claimed ~= claimed or math.abs(claimed) == math.huge then
		return now
	end
	return math.clamp(claimed, now - RewindBuffer.MAX_REWIND, now)
end

-- True when the segment from origin along offset (its length is the
-- wrench range) passes within radius of center. s is how far along the
-- swing the closest point is, clamped to the swing itself, so a target
-- behind the player or past the wrench's reach is not hit.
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
