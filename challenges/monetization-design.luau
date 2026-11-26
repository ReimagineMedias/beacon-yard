--!strict

-- Starts from m14-ship.
-- Level 3 check for the monetization-design lesson: one contextual offer
-- after a near-miss drill, never during a drill, capped per session, and
-- written without pressure words. Pure logic, so no prompt opens and no
-- Robux is spent. Not part of the default suite.

type DrillResult = { downed: boolean, endHealth: number }

type OfferState = {
	phase: string,
	coins: number,
	shieldCharges: number,
	drillsPlayed: number,
	offersThisSession: number,
	lastOfferAt: number?,
	lastPurchaseAt: number?,
	now: number,
}

local Offer = require(script.Parent:WaitForChild("work"):WaitForChild("offer_rules")) :: {
	NEAR_MISS_HEALTH: number,
	MAX_PER_SESSION: number,
	COOLDOWN_SECONDS: number,
	MIN_DRILLS_FOR_ROBUX: number,
	SHIELD_PRICE: number,
	MAX_COPY_LENGTH: number,
	PRESSURE_WORDS: { string },
	nearMiss: (result: DrillResult) -> boolean,
	decide: (state: OfferState, result: DrillResult) -> (string, string),
	copy: (kind: string, price: number) -> string,
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

-- A player who has played a few drills, has 12 coins, no Shield and has
-- seen no offer yet, checked right after a drill.
local function base(): OfferState
	return {
		phase = "Cooldown",
		coins = 12,
		shieldCharges = 0,
		drillsPlayed = 5,
		offersThisSession = 0,
		lastOfferAt = nil,
		lastPurchaseAt = nil,
		now = 5000,
	}
end

local DOWNED: DrillResult = { downed = true, endHealth = 0 }
local CLOSE: DrillResult = { downed = false, endHealth = 15 }
local SAFE: DrillResult = { downed = false, endHealth = 70 }

local function check(
	ctx: ChallengeCtx?,
	name: string,
	state: OfferState,
	result: DrillResult,
	kind: string,
	why: string
)
	local gotKind, gotWhy = Offer.decide(state, result)
	expect(
		ctx,
		name,
		gotKind == kind and gotWhy == why,
		string.format("expected %s/%s, got %s/%s", kind, why, tostring(gotKind), tostring(gotWhy))
	)
end

-- A pressure word as a whole word ("now" but not "know" or "snow"), any
-- case. "!" is not a letter, so it matches anywhere.
local function hasPressure(text: string): string?
	local lower = string.lower(text)
	for _, word in Offer.PRESSURE_WORDS do
		local lowerWord = string.lower(word)
		local found = if string.find(lowerWord, "%a") == nil
			then string.find(lower, lowerWord, 1, true)
			else string.find(lower, "%f[%w]" .. lowerWord .. "%f[%W]")
		if found then
			return word
		end
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	expect(ctx, "pressure_whole_word", hasPressure("Pick it up now") == "now", "now is a pressure word")
	expect(ctx, "pressure_inside_words", hasPressure("I know it snows") == nil, "know and snow must not count as now")
	expect(ctx, "near_miss_downed", Offer.nearMiss(DOWNED) == true, "a downed player had a near miss")
	expect(ctx, "near_miss_one_hit", Offer.nearMiss(CLOSE) == true, "15 health left is one drone hit from down")
	expect(ctx, "near_miss_safe", Offer.nearMiss(SAFE) == false, "70 health left is a comfortable win")
	expect(
		ctx,
		"near_miss_zero_alive",
		Offer.nearMiss({ downed = false, endHealth = 0 }) == false,
		"endHealth must be above 0 to count as a close survival"
	)

	local active = base()
	active.phase = "Active"
	check(ctx, "never_mid_drill", active, DOWNED, "none", "in-drill")
	local idle = base()
	idle.phase = "Idle"
	check(ctx, "only_in_cooldown", idle, DOWNED, "none", "not-cooldown")
	check(ctx, "no_offer_after_easy_drill", base(), SAFE, "none", "no-near-miss")

	local capped = base()
	capped.offersThisSession = 2
	check(ctx, "session_cap", capped, DOWNED, "none", "session-cap")
	local recent = base()
	recent.lastOfferAt = 4700
	check(ctx, "offer_cooldown", recent, DOWNED, "none", "cooldown")
	local bought = base()
	bought.lastPurchaseAt = 4900
	check(ctx, "just_bought", bought, DOWNED, "none", "just-bought")
	local shielded = base()
	shielded.shieldCharges = 1
	check(ctx, "already_shielded", shielded, DOWNED, "none", "shielded")

	local rich = base()
	rich.coins = 40
	check(ctx, "shield_for_coins_first", rich, CLOSE, "shield", "ok")
	local newcomer = base()
	newcomer.drillsPlayed = 2
	check(ctx, "no_robux_for_newcomers", newcomer, DOWNED, "none", "too-new")
	check(ctx, "coin_pack_last", base(), DOWNED, "coin-pack", "ok")
	local later = base()
	later.lastOfferAt = 4400
	later.lastPurchaseAt = 4400
	later.offersThisSession = 1
	check(ctx, "cooldowns_expire", later, DOWNED, "coin-pack", "ok")

	expect(ctx, "copy_none_empty", Offer.copy("none", 0) == "", "no offer, no words")
	for _, case in { { "shield", 40 }, { "coin-pack", 99 } } do
		local kind, price = case[1] :: string, case[2] :: number
		local text = Offer.copy(kind, price)
		expect(
			ctx,
			"copy_" .. kind .. "_price",
			string.find(text, tostring(price), 1, true) ~= nil,
			"mention " .. price
		)
		expect(ctx, "copy_" .. kind .. "_length", #text > 0 and #text <= Offer.MAX_COPY_LENGTH, "1 to 48 characters")
		local word = hasPressure(text)
		expect(ctx, "copy_" .. kind .. "_calm", word == nil, "pressure word: " .. tostring(word))
	end
end

return {
	name = "monetization-design",
	milestone = "m14-ship",
	run = run,
}
