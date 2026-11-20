--!strict

-- Starts from m11-two-places.
-- Level 2 for the multi-place chapter: a third place.
-- PlaceRole is plain Luau, so run this from either command bar:
--   require(game.ReplicatedStorage.GameTests.challenges["place-role"]).run(nil)
-- PlaceRole.resolve takes an optional fourth argument, the practice place
-- id. A server running in it is "Practice", but only when the lobby and
-- yard ids are set too. Every existing answer must stay the same. Not
-- part of the default suite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAME = "place_role_practice"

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

	local PlaceRole = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlaceRole")) :: {
		resolve: (placeId: number, lobbyId: number, yardId: number, practiceId: number?) -> string,
	}

	local practice = PlaceRole.resolve(33, 11, 22, 33)
	local lobby = PlaceRole.resolve(11, 11, 22, 33)
	local match = PlaceRole.resolve(22, 11, 22, 33)
	local stranger = PlaceRole.resolve(44, 11, 22, 33)
	local unset = PlaceRole.resolve(33, 11, 22, 0)
	local noYard = PlaceRole.resolve(33, 11, 0, 33)
	local old = PlaceRole.resolve(11, 11, 22)
	if practice ~= "Practice" then
		expect(NAME, false, "place 33 with practice id 33 was " .. practice .. ", wanted Practice")
	elseif lobby ~= "Lobby" or match ~= "Match" or stranger ~= "Solo" or old ~= "Lobby" then
		expect(NAME, false, string.format("lobby=%s match=%s stranger=%s old=%s", lobby, match, stranger, old))
	elseif unset ~= "Solo" or noYard ~= "Solo" then
		expect(NAME, false, string.format("a practice id of 0 gave %s, and a missing yard id gave %s", unset, noYard))
	else
		expect(NAME, true, "")
	end
end

return {
	name = "place-role",
	milestone = "m11-two-places",
	run = run,
}
