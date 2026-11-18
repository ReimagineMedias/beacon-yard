--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the mobile-budgets Level 3 challenge.
-- Three budget rules a phone build has to respect.
-- challenges/mobile-budgets.luau calls them. Do not edit that test.
-- textureCost: graphics memory follows the pixel count, not the file size.
--   Return the cost relative to a 512 by 512 texture (512 x 512 is 1).
-- radiiValid: StreamingTargetRadius must be larger than StreamingMinRadius.
-- streamingCanHide: can instance streaming be the reason a part is missing on
--   a client? Only descendants of Workspace stream, and only when
--   StreamingEnabled is on.

local Work = {}

function Work.textureCost(width: number, height: number): number
	return width / 512
end

function Work.radiiValid(minRadius: number, targetRadius: number): boolean
	return targetRadius >= minRadius
end

function Work.streamingCanHide(container: string, streamingEnabled: boolean): boolean
	return container == "Workspace"
end

return Work
