--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the performance Level 3 challenge.
-- MapBuilder emits 10 on the crystal and 4 on each of 6 pads.
-- ExhibitService emits 8 on the lamp. The sum is 42, including Idle.

local Work = {}

function Work.particlesPerSecond(crystalRate: number, padCount: number, padRate: number, lampRate: number): number
	return crystalRate + padRate + lampRate
end

return Work
