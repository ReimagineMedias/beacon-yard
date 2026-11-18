--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts localization_work.luau with a fake
-- translator, so no LocalizationService call or published table is needed.

local Work = require(script.Parent:WaitForChild("localization_work")) :: {
	KEY: string,
	nextDrillText: (translator: any, seconds: number) -> string,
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

-- A fake Translator: it records what it was asked and answers in French.
local function fakeTranslator()
	local calls: { { key: string, args: { [string]: any } } } = {}
	local translator = {}
	function translator.FormatByKey(_self: any, key: string, args: { [string]: any }): string
		table.insert(calls, { key = key, args = args })
		return "Prochain exercice dans " .. tostring(args.Seconds) .. " s"
	end
	return translator, calls
end

-- A translator whose call throws, the way FormatByKey does for a missing key.
local function brokenTranslator()
	local translator = {}
	function translator.FormatByKey(_self: any, _key: string, _args: any): string
		error("FormatByKey: key not found")
	end
	return translator
end

return {
	name = "localization",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		local translator, calls = fakeTranslator()
		local text = Work.nextDrillText(translator, 4.2)
		expect(
			ctx,
			"uses_translator",
			#calls == 1,
			"nextDrillText must call FormatByKey once, called " .. tostring(#calls)
		)
		local call = calls[1]
		expect(ctx, "uses_key", call ~= nil and call.key == Work.KEY, "the key should be " .. Work.KEY)
		expect(
			ctx,
			"rounds_up",
			call ~= nil and call.args.Seconds == 5,
			"4.2 seconds shows as 5, like the HUD, got " .. tostring(call and call.args.Seconds)
		)
		expect(
			ctx,
			"returns_translation",
			text == "Prochain exercice dans 5 s",
			"return what the translator gave, got " .. text
		)

		local english = Work.nextDrillText(nil, 3)
		expect(
			ctx,
			"fallback_english",
			english == "Next drill in 3s",
			"with no translator keep the English line, got " .. english
		)

		local safe = Work.nextDrillText(brokenTranslator(), 2)
		expect(
			ctx,
			"fallback_on_error",
			safe == "Next drill in 2s",
			"a throwing translator must not break the HUD, got " .. safe
		)

		local negative = Work.nextDrillText(nil, -1)
		expect(ctx, "never_negative", negative == "Next drill in 0s", "a late tick shows 0, got " .. negative)
	end,
}
