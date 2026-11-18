--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the animation Level 3 challenge.
-- trackFor copies the m06 CombatClient cache: one track for every
-- character, so a respawned character keeps a track that belongs to the
-- old, destroyed Animator. blend ignores priority entirely.
-- challenges/animation.luau asserts the rules from the animation lesson.

export type BlendTrack = {
	name: string,
	rank: number,
	weight: number,
}

local Work = {}

-- Returns the track for this animator, calling load at most once per
-- animator. load stands in for animator:LoadAnimation(animation).
function Work.trackFor(cache: { [unknown]: unknown }, _animator: unknown, load: () -> unknown): unknown
	if cache.track == nil then
		cache.track = load()
	end
	return cache.track
end

-- Returns the share of one joint each track gets. Higher rank goes first,
-- evaluation stops once the shares add up to 1, and tracks with the same
-- rank split what is left in proportion to their weights.
function Work.blend(tracks: { BlendTrack }): { [string]: number }
	local shares: { [string]: number } = {}
	for _, track in tracks do
		shares[track.name] = track.weight
	end
	return shares
end

return Work
