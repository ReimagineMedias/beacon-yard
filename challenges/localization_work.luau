--!strict

-- Starts from m06-drone-wrench.
-- Learner file for the localization Level 3 challenge.
-- Hud.luau builds the Cooldown line with string.format("Next drill in %ds", n).
-- A translation table cannot match that finished string for every n.
-- nextDrillText must ask the translator for a key with a parameter instead,
-- and fall back to English when no translator loaded.
-- challenges/localization.luau passes in a fake translator. Do not edit it.

local Work = {}

Work.KEY = "Hud_NextDrill"

export type TranslatorLike = {
	FormatByKey: (self: TranslatorLike, key: string, args: { [string]: any }) -> string,
}

function Work.nextDrillText(translator: TranslatorLike?, seconds: number): string
	return string.format("Next drill in %ds", math.max(0, math.ceil(seconds)))
end

return Work
