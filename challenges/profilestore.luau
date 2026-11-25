--!strict

-- Starts from m10-memory.
-- Level 3 for the ProfileStore chapter: a new saved field, dronesDowned.
-- Run it with RunGameTests:Invoke("profilestore", "profilestore-new-field")
-- (see the challenges README), because it reads the live DataService and the
-- runner requires it in the server script's require cache.
-- The template must hold dronesDowned = 0, and Reconcile() must add it to
-- a profile saved before the field existed. Uses ProfileStore's Mock, so
-- no DataStore access is needed. Not part of the default suite.

local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local NAME = "profilestore_new_field"

type Data = { [string]: unknown }
type MockProfile = {
	Data: Data,
	Reconcile: (self: MockProfile) -> (),
	EndSession: (self: MockProfile) -> (),
}
type MockStore = {
	StartSessionAsync: (self: MockStore, key: string) -> MockProfile?,
	RemoveAsync: (self: MockStore, key: string) -> boolean,
}

local function serverModule(name: string): ModuleScript?
	local server = ServerScriptService:FindFirstChild("Server")
	local child = server and server:FindFirstChild(name)
	if child ~= nil and child:IsA("ModuleScript") then
		return child
	end
	return nil
end

local function run(ctx: { expect: ((name: string, ok: boolean, reason: string) -> ())? }?)
	local function expect(name: string, ok: boolean, reason: string)
		if type(ctx) == "table" and ctx.expect then
			ctx.expect(name, ok, reason)
		elseif ok then
			print("TEST PASS " .. name)
		else
			print("TEST FAIL " .. name .. ": " .. reason)
		end
	end

	local migrationModule = serverModule("DataMigration")
	local dataModule = serverModule("DataService")
	if migrationModule == nil or dataModule == nil then
		expect(NAME, false, "DataMigration or DataService is missing")
		return
	end
	local DataMigration = require(migrationModule) :: { template: () -> Data }
	local DataService = require(dataModule) :: { profileStore: () -> { Mock: MockStore } }

	local template = DataMigration.template()
	if template.dronesDowned ~= 0 then
		expect(NAME, false, "DataMigration.template() has no dronesDowned = 0")
		return
	end

	local mock = DataService.profileStore().Mock
	local key = "Challenge_" .. string.gsub(HttpService:GenerateGUID(false), "-", "")
	local profile = mock:StartSessionAsync(key)
	if profile == nil then
		expect(NAME, false, "Mock:StartSessionAsync returned nil")
		return
	end
	-- Pretend this profile was saved by m10, before the field existed.
	profile.Data.dronesDowned = nil
	profile:Reconcile()
	local filled = profile.Data.dronesDowned
	profile:EndSession()
	mock:RemoveAsync(key)
	if filled == 0 then
		expect(NAME, true, "")
	else
		expect(NAME, false, "after Reconcile dronesDowned is " .. tostring(filled))
	end
end

return {
	name = "profilestore",
	milestone = "m10-memory",
	run = run,
}
