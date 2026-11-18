--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts live_ops_migration.upgrade.
-- Old records go through the learner's chain: v1 to v2 to v3, in order,
-- safe to run twice, and no unknown field is lost.

local Migration = require(script.Parent:WaitForChild("work"):WaitForChild("live_ops_migration")) :: {
	upgrade: (profile: { [string]: unknown }) -> { [string]: unknown },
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

local function speedPass(profile: { [string]: unknown }): unknown
	local passes = profile.passes
	if typeof(passes) ~= "table" then
		return nil
	end
	return (passes :: { [string]: unknown }).speed
end

local function same(a: { [string]: unknown }, b: { [string]: unknown }): boolean
	for key, value in a do
		if key == "passes" then
			if speedPass(a) ~= speedPass(b) then
				return false
			end
		elseif b[key] ~= value then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

return {
	name = "live-ops-migration",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local v1 = Migration.upgrade({ coins = 40 })
		expect(
			ctx,
			"v1_reaches_v3",
			v1.version == 3 and v1.coins == 40 and speedPass(v1) == false and v1.speedOwned == nil,
			"an unversioned record needs version 3, passes.speed false and no speedOwned left"
		)

		local v2 = Migration.upgrade({ version = 2, coins = 7, speedOwned = true })
		expect(
			ctx,
			"order_matters",
			v2.version == 3 and speedPass(v2) == true and v2.speedOwned == nil,
			"v2 to v3 must carry speedOwned = true into passes.speed"
		)

		local v1Explicit = Migration.upgrade({ version = 1, coins = 5 })
		expect(
			ctx,
			"explicit_v1",
			v1Explicit.version == 3 and speedPass(v1Explicit) == false,
			"version = 1 is the same as no version"
		)

		local old = Migration.upgrade({ coins = 3, nickname = "Rivet", sessionJob = "abc" })
		expect(
			ctx,
			"unknown_fields_kept",
			old.nickname == "Rivet" and old.sessionJob == "abc",
			"fields the chain does not know must come through"
		)

		local once = Migration.upgrade({ version = 2, coins = 9, speedOwned = true, nickname = "Bolt" })
		local twice = Migration.upgrade(once)
		expect(ctx, "idempotent", same(once, twice) and twice.version == 3, "upgrading a v3 record changes nothing")

		local current = { version = 3, coins = 12, passes = { speed = true } }
		local kept = Migration.upgrade(current)
		expect(
			ctx,
			"v3_untouched",
			kept.version == 3 and kept.coins == 12 and speedPass(kept) == true,
			"a v3 record keeps its passes"
		)

		local future = Migration.upgrade({ version = 4, coins = 1, hats = 2 })
		expect(
			ctx,
			"future_not_downgraded",
			future.version == 4 and future.hats == 2,
			"a newer record from a newer server must not be rewritten"
		)

		local input = { version = 2, coins = 2, speedOwned = true }
		Migration.upgrade(input)
		expect(
			ctx,
			"input_untouched",
			input.version == 2 and input.speedOwned == true,
			"upgrade must return a new table, not edit the one it was given"
		)
	end,
}
