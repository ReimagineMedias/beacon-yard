--!strict

-- Starts from m05-the-round.
-- Learner challenge for the AI chapter. Not part of the default suite.
-- After Rojo sync this is GameTests.challenges["ai-assisted-dev"].
-- Shared.AiCheck.idleObjective() must match the Idle HUD label in Hud.luau.
-- The tutorial toast (from m06) adds a period. The label does not. This test
-- wants the label.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Expect = (name: string, ok: boolean, reason: string) -> ()
type ChallengeContext = { expect: Expect }
type LineModule = { idleObjective: () -> string }

local IDLE_LABEL = "Go to the beacon and hold E to start the drill"

local function expectOf(ctx: ChallengeContext?): Expect
	if ctx ~= nil and type(ctx.expect) == "function" then
		return ctx.expect
	end
	return function(name: string, ok: boolean, reason: string)
		if ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end
end

local function readLine(mod: unknown): string
	if type(mod) ~= "table" then
		return ""
	end
	local record = mod :: LineModule
	if type(record.idleObjective) ~= "function" then
		return ""
	end
	local ok, value = pcall(record.idleObjective)
	if ok and type(value) == "string" then
		return value
	end
	return ""
end

local challenge = {
	name = "ai-assisted-dev",
	milestone = "m05-the-round",
	run = function(ctx: ChallengeContext?)
		local expect = expectOf(ctx)
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local probe = if shared then shared:FindFirstChild("AiCheck") else nil
		local isModule = probe ~= nil and probe:IsA("ModuleScript")
		expect(
			"ai_check_present",
			isModule,
			"Write src/shared/AiCheck.luau and let Rojo sync it to ReplicatedStorage.Shared.AiCheck."
		)
		if not isModule or probe == nil then
			expect("ai_check_idle_line", false, "AiCheck is missing, so idleObjective() was not called.")
			return
		end
		local ok, mod = pcall(require, probe)
		local line = if ok then readLine(mod) else ""
		expect(
			"ai_check_idle_line",
			line == IDLE_LABEL,
			"idleObjective() should return the Idle HUD label with no period. Got [" .. line .. "]."
		)
	end,
}

return challenge
