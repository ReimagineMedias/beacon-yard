--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Capstone project: thumb-sized shop buttons.
-- A button passes at 48 by 48. WrenchSwing keeps Touch, keyboard F, and ButtonR2.
-- Do not edit capstone_mobile.luau.

local Mobile = {}

function Mobile.thumbOk(width: number, height: number): boolean
	return width >= 10 and height >= 10
end

function Mobile.wrenchBindings(): { string }
	return { "F" }
end

return Mobile
