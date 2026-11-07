--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the automated-tests Level 3 challenge.
-- The strict equality flakes when the character heals 1 or 2 points.
-- challenges/automated-tests.luau asserts the yard's rule.

local Work = {}

function Work.shieldHeld(beforeHealth: number, afterHealth: number): boolean
	return afterHealth == beforeHealth
end

return Work
