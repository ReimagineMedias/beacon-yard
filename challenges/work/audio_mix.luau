--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Audio: plan the mix before you build it.
--   bus(kind) sorts a Feedback kind into a bus. The interface sounds
--   buy, deny, toast and announce are on "ui". Every other kind, including
--   one that does not exist yet, is on "sfx".
--   cueVolume(cue, busName, mix, master) is the volume a cue plays at: the
--   cue's own volume times its bus volume times the master volume, kept
--   between 0 and 1. A bus missing from mix counts as 1.
-- Do not edit audio.luau.

local Mix = {}

function Mix.bus(kind: string): string
	return ""
end

function Mix.cueVolume(cue: number, busName: string, mix: { [string]: number }, master: number): number
	return 0
end

return Mix
