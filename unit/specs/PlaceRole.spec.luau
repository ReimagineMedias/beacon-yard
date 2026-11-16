--!strict

-- A server's role comes from its place id and the ids you configured.
-- With either place id at 0 the game stays one place, whatever the id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PlaceRole = require(ReplicatedStorage.Shared.PlaceRole)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("PlaceRole.resolve", function()
	it("is the lobby in the start place", function()
		expect(PlaceRole.resolve(11, 11, 22)).toBe("Lobby")
	end)

	it("is a match in the yard place", function()
		expect(PlaceRole.resolve(22, 11, 22)).toBe("Match")
	end)

	it("is solo in any other place", function()
		expect(PlaceRole.resolve(33, 11, 22)).toBe("Solo")
	end)

	it("is solo until both ids are set", function()
		expect(PlaceRole.resolve(11, 0, 22)).toBe("Solo")
		expect(PlaceRole.resolve(22, 11, 0)).toBe("Solo")
		expect(PlaceRole.resolve(0, 0, 0)).toBe("Solo")
	end)
end)
