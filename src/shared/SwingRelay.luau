--!strict

-- Who sees a wrench swing (m16). With no uploaded swing animation the
-- client turns Tool.Grip through a short arc, and a Grip change made on
-- one client stays on that client. So the server relays each swing it
-- accepted: it tells every other client, and each of them plays the same
-- arc on that player's wrench. A real AnimationTrack needs none of this,
-- because the server made the Animator and the animation replicates.
--
-- This module is the pure part: whether a relay is needed, and who gets
-- it. CombatService does the sending and CombatClient plays the arc.

local SwingRelay = {}

-- True when the swing is the procedural arc, which is the case when
-- there is no usable swing animation asset (Ids.asset gave nil).
function SwingRelay.needed(animationAsset: string?): boolean
	return animationAsset == nil
end

-- Everyone in `players` except the swinger, in the same order. The
-- swinger already plays their own arc, so they never get the relay.
function SwingRelay.recipients<T>(players: { T }, swinger: T): { T }
	local others: { T } = {}
	for _, player in players do
		if player ~= swinger then
			table.insert(others, player)
		end
	end
	return others
end

return SwingRelay
