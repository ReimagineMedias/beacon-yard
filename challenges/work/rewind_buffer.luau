--!strict

-- Starts from m14-ship.
-- Learner file for the server authority challenge. A player at 250 ms of
-- lag sees the drone and the crawler where they were a moment ago, so a
-- swing that looked perfect on their screen misses the target's current
-- position on the server. The fix keeps a short position history for each
-- target and checks the swing against where the target was at the time the
-- player saw it, never further back than MAX_REWIND.
--
-- Do not edit server-authority.luau.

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

-- Adds a sample. Samples arrive in time order. Drop every sample older
-- than the newest time minus HISTORY_SECONDS, so the history never grows
-- without limit. The stock version keeps everything.
function RewindBuffer.push(history: History, t: number, position: Vector3)
	table.insert(history.samples, { t = t, position = position })
end

-- Where the target was at time t: blend the two samples around t. Before
-- the oldest sample, the oldest; after the newest, the newest. nil when
-- there are no samples. The stock version always answers "now".
function RewindBuffer.at(history: History, t: number): Vector3?
	local newest = history.samples[#history.samples]
	return if newest then newest.position else nil
end

-- The time to judge a swing at. The client claims the server time it was
-- looking at. Never later than now, never earlier than now - MAX_REWIND,
-- and now itself when the claim is not a finite number.
function RewindBuffer.rewindTime(now: number, claimed: unknown): number
	return claimed :: number
end

-- True when the segment from origin along offset (its length is the
-- wrench range) passes within radius of center. The stock version only
-- checks the far end of the swing.
function RewindBuffer.rayHitsSphere(origin: Vector3, offset: Vector3, center: Vector3, radius: number): boolean
	return (origin + offset - center).Magnitude <= radius
end

return RewindBuffer
