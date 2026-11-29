--!strict

-- When a kill switch is off, RemoteGuard stops the call before the
-- handler and tells the player why, with the text the service itself
-- would use. The spec swaps FlagService.enabled and Remotes.get for
-- stand-ins, so no config or real remote is needed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LiveFlags = require(ReplicatedStorage.Shared.LiveFlags)
local RemoteGuard = require(ServerStorage.Server.RemoteGuard)
local FlagService = require(ServerStorage.Server.FlagService)
local Remotes = require(ServerStorage.Server.Remotes)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

type Sent = { player: unknown, remote: string, kind: unknown, text: unknown }

local nextUserId = 0

-- A fresh stand-in player per test, so the token buckets never carry over.
local function fakePlayer(): Player
	nextUserId += 1
	-- No leaderstats: a call that gets past the switch fails the profile check.
	return (
		{
			UserId = nextUserId,
			Name = "Tester",
			FindFirstChild = function()
				return nil
			end,
		} :: unknown
	) :: Player
end

-- Runs one RemoteGuard.check with the given switches off and returns what
-- check said plus every message fired at the player.
local function checkWith(off: { [string]: boolean }, name: string, args: { unknown }): (boolean, string?, { Sent })
	local sent: { Sent } = {}
	local realEnabled = FlagService.enabled
	local realGet = Remotes.get
	local flags = FlagService :: { enabled: (feature: string) -> boolean }
	local remotes = Remotes :: { get: (name: string) -> RemoteEvent }
	flags.enabled = function(feature: string): boolean
		return off[feature] ~= true
	end
	remotes.get = function(remote: string): RemoteEvent
		return (
			{
				FireClient = function(_self: unknown, player: unknown, kind: unknown, text: unknown)
					table.insert(sent, { player = player, remote = remote, kind = kind, text = text })
				end,
			} :: unknown
		) :: RemoteEvent
	end
	local ok, passed, reason = pcall(RemoteGuard.check, name, fakePlayer(), args, #args)
	flags.enabled = realEnabled
	remotes.get = realGet
	if not ok then
		error(passed, 0)
	end
	return passed :: boolean, reason :: string?, sent
end

describe("RemoteGuard and kill switches", function()
	it("stops a shop buy while the shop is off and tells the player", function()
		local passed, _, sent = checkWith({ shop = true }, "ShopBuy", { "Shield" })
		expect(passed).toBe(false)
		expect(#sent).toBe(1)
		expect(sent[1].remote).toBe("Feedback")
		expect(sent[1].kind).toBe("deny")
		expect(sent[1].text).toBe("Shop is paused for maintenance")
	end)

	it("uses the service's own text for quests and upgrades", function()
		local _, _, quests = checkWith({ quests = true }, "ClaimQuest", { "daily_1" })
		expect(quests[1].text).toBe(LiveFlags.pausedMessage("quests"))
		local _, _, upgrades = checkWith({ upgrades = true }, "Upgrade", { "Wrench" })
		expect(upgrades[1].text).toBe(LiveFlags.pausedMessage("upgrades"))
	end)

	it("sends nothing when the feature is on", function()
		local _, _, sent = checkWith({}, "ShopBuy", { "Shield" })
		expect(#sent).toBe(0)
	end)

	it("does not toast a bad call, even with the shop off", function()
		local passed, _, sent = checkWith({ shop = true }, "ShopBuy", { 42 })
		expect(passed).toBe(false)
		expect(#sent).toBe(0)
	end)

	it("names a real kill switch for every rule with a feature", function()
		for _, rule in RemoteGuard.RULES do
			local feature = rule.feature
			if feature ~= nil then
				expect(LiveFlags.pausedMessage(feature)).never.toBeNil()
			end
		end
	end)
end)
