--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for the animation lesson: one track per Animator, and the
-- priority and weight rule for one joint. Pure Luau; it needs no uploaded
-- animation. Not part of the default suite. Asserts animation_work.

local Work = require(script.Parent:WaitForChild("animation_work")) :: {
	trackFor: (cache: { [unknown]: unknown }, animator: unknown, load: () -> unknown) -> unknown,
	blend: (tracks: { { name: string, rank: number, weight: number } }) -> { [string]: number },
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

local function near(value: number?, target: number): boolean
	return value ~= nil and math.abs(value - target) < 1e-6
end

local function share(shares: { [string]: number }, name: string): string
	return tostring(shares[name])
end

return {
	name = "animation",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local loads = 0
		local function load(): unknown
			loads += 1
			return { id = loads }
		end
		local cache: { [unknown]: unknown } = {}
		local oldAnimator = { name = "old character" }
		local newAnimator = { name = "new character" }

		local first = Work.trackFor(cache, oldAnimator, load)
		local again = Work.trackFor(cache, oldAnimator, load)
		expect(
			ctx,
			"track_cached",
			first ~= nil and first == again and loads == 1,
			string.format("one animator should load once, loaded %d times", loads)
		)

		local fresh = Work.trackFor(cache, newAnimator, load)
		expect(
			ctx,
			"track_per_animator",
			fresh ~= nil and fresh ~= first and loads == 2,
			"a new character's Animator needs its own track"
		)

		local override = Work.blend({
			{ name = "Walk", rank = 2, weight = 1 },
			{ name = "Swing", rank = 4, weight = 1 },
		})
		expect(
			ctx,
			"blend_override",
			near(override.Swing, 1) and near(override.Walk, 0),
			"a full-weight higher rank should leave nothing for Walk, got Swing="
				.. share(override, "Swing")
				.. " Walk="
				.. share(override, "Walk")
		)

		local half = Work.blend({
			{ name = "Swing", rank = 4, weight = 0.5 },
			{ name = "Walk", rank = 2, weight = 1 },
			{ name = "Idle", rank = 1, weight = 1 },
		})
		expect(
			ctx,
			"blend_share",
			near(half.Swing, 0.5) and near(half.Walk, 0.5) and near(half.Idle, 0),
			"Swing 0.5 should leave 0.5 for Walk and none for Idle, got Swing="
				.. share(half, "Swing")
				.. " Walk="
				.. share(half, "Walk")
				.. " Idle="
				.. share(half, "Idle")
		)

		local same = Work.blend({
			{ name = "PunchA", rank = 3, weight = 1 },
			{ name = "PunchB", rank = 3, weight = 1 },
		})
		expect(
			ctx,
			"blend_same_rank",
			near(same.PunchA, 0.5) and near(same.PunchB, 0.5),
			"equal ranks over 1 should be normalised, got PunchA="
				.. share(same, "PunchA")
				.. " PunchB="
				.. share(same, "PunchB")
		)
	end,
}
