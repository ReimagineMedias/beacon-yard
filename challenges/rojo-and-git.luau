--!strict

-- Starts from m03-coins-count.
-- Learner challenge for the Rojo chapter. Not part of the default suite.
-- Rojo maps challenges/ to ReplicatedStorage.GameTests.challenges, so this
-- module appears as GameTests.challenges["rojo-and-git"] after a sync. Call run from the server
-- during Play. ctx.expect(name, ok, reason) prints, or you can pass nil.

local ServerScriptService = game:GetService("ServerScriptService")

type Expect = (name: string, ok: boolean, reason: string) -> ()
type ChallengeContext = { expect: Expect }
type StampModule = { stamp: () -> string }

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

local function readStamp(mod: unknown): string
	if type(mod) ~= "table" then
		return ""
	end
	local record = mod :: StampModule
	if type(record.stamp) ~= "function" then
		return ""
	end
	local ok, value = pcall(record.stamp)
	if ok and type(value) == "string" then
		return value
	end
	return ""
end

local challenge = {
	name = "rojo-and-git",
	milestone = "m03-coins-count",
	run = function(ctx: ChallengeContext?)
		local expect = expectOf(ctx)
		local server = ServerScriptService:FindFirstChild("Server")
		local probe = if server then server:FindFirstChild("SyncProbe") else nil
		local isModule = probe ~= nil and probe:IsA("ModuleScript")
		expect(
			"sync_probe_synced",
			isModule,
			"Save src/server/SyncProbe.luau and connect Rojo. Server.SyncProbe should be a ModuleScript."
		)
		if not isModule or probe == nil then
			expect("sync_probe_stamp", false, "SyncProbe is missing, so stamp() was not called.")
			return
		end
		local ok, mod = pcall(require, probe)
		local stamp = if ok then readStamp(mod) else ""
		expect("sync_probe_stamp", stamp == "rojo-sync", "stamp() should return rojo-sync, got " .. stamp)
	end,
}

return challenge
