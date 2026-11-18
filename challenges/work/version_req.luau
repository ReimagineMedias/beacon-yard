--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Ecosystem tools: the version rule that Wally and Cargo share.
-- satisfies(requirement, version) says whether a release fits what a
-- manifest asks for. Both are plain "major.minor.patch" numbers.
-- "1.2.3" and "^1.2.3" are the same caret rule: any release that is at least
-- 1.2.3 and keeps the left-most non-zero number (1.x.y stays on major 1,
-- 0.2.x stays on minor 2, 0.0.3 means exactly 0.0.3).
-- "~1.2.3" allows patch changes only (>=1.2.3, <1.3.0).
-- "=1.2.3" allows exactly 1.2.3.
-- Compare numbers as numbers: 1.10.0 is newer than 1.9.0.
-- Anything that is not a version or a requirement returns false, never an error.
-- Do not edit ecosystem-tools.luau.

local VersionReq = {}

function VersionReq.satisfies(requirement: string, version: string): boolean
	return requirement == version
end

return VersionReq
