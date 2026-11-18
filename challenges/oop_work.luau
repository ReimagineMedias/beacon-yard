--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the oop Level 3 challenge.
-- Make Cooldown a class. Cooldown.new(gap) returns an object whose
-- methods live on Cooldown and are shared through its metatable.
-- cooldown:ready(now) says whether at least gap seconds have passed
-- since the last use. cooldown:use(now) returns ready(now), and records
-- now only when it returns true. challenges/oop.luau checks the rules.

local Cooldown = {}
Cooldown.__index = Cooldown

export type Cooldown = typeof(setmetatable({} :: { gap: number, last: number? }, Cooldown))

function Cooldown.new(gap: number): Cooldown
	error("Cooldown.new is not written yet (gap " .. tostring(gap) .. ")")
end

function Cooldown.ready(_self: Cooldown, _now: number): boolean
	return false
end

function Cooldown.use(_self: Cooldown, _now: number): boolean
	return false
end

return Cooldown
