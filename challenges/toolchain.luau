--!strict

-- Starts from m03-coins-count.
-- Learner challenge for the toolchain chapter. Not part of the default suite.
-- After Rojo sync this is GameTests.challenges.toolchain.
-- It checks that Wally's Promise package is in the place and that
-- Shared.WallyProbe.tag() returns "promise".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Expect = (name: string, ok: boolean, reason: string) -> ()
type ChallengeContext = { expect: Expect }
type ProbeModule = { tag: () -> string }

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

local function readTag(mod: unknown): string
	if type(mod) ~= "table" then
		return ""
	end
	local record = mod :: ProbeModule
	if type(record.tag) ~= "function" then
		return ""
	end
	local ok, value = pcall(record.tag)
	if ok and type(value) == "string" then
		return value
	end
	return ""
end

local challenge = {
	name = "toolchain",
	milestone = "m03-coins-count",
	run = function(ctx: ChallengeContext?)
		local expect = expectOf(ctx)
		local packages = ReplicatedStorage:FindFirstChild("Packages")
		local promiseModule = if packages then packages:FindFirstChild("Promise") else nil
		expect(
			"wally_promise_present",
			promiseModule ~= nil and promiseModule:IsA("ModuleScript"),
			"Map the Wally Packages folder to ReplicatedStorage.Packages and install evaera/promise@4.0.0."
		)
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local probe = if shared then shared:FindFirstChild("WallyProbe") else nil
		local isModule = probe ~= nil and probe:IsA("ModuleScript")
		expect(
			"wally_probe_present",
			isModule,
			"Add src/shared/WallyProbe.luau. Rojo should show ReplicatedStorage.Shared.WallyProbe."
		)
		if not isModule or probe == nil then
			expect("wally_probe_tag", false, "WallyProbe is missing, so tag() was not called.")
			return
		end
		local ok, mod = pcall(require, probe)
		local tag = if ok then readTag(mod) else ""
		expect("wally_probe_tag", tag == "promise", "WallyProbe.tag() should return promise, got " .. tag)
	end,
}

return challenge
