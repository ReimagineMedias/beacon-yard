--!strict

-- Starts from m06-drone-wrench.
-- Not part of the default suite. Asserts publishing_record.luau against
-- the ids in your Ids.local.luau, for an experience you published as private.

local Ids = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ids")) :: {
	UNIVERSE_ID: number,
	PLACE_ID: number,
	COIN_PACK_PRODUCT_ID: number,
}

local Record = require(script.Parent:WaitForChild("publishing_record")) :: {
	name: string,
	universeId: number,
	placeId: number,
	productId: number,
	publicRelease: boolean,
	playersCanJoin: () -> boolean,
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

return {
	name = "publishing",
	milestone = "m06-drone-wrench",
	run = function(ctx: ChallengeCtx?)
		expect(ctx, "experience_name", Record.name ~= "", "the record has no experience name")
		expect(
			ctx,
			"ids_set",
			Ids.UNIVERSE_ID > 0 and Ids.PLACE_ID > 0 and Ids.COIN_PACK_PRODUCT_ID > 0,
			"set UNIVERSE_ID, PLACE_ID and COIN_PACK_PRODUCT_ID in Ids.local.luau"
		)
		expect(
			ctx,
			"universe_id",
			Record.universeId > 0 and Record.universeId == Ids.UNIVERSE_ID,
			"universe " .. tostring(Record.universeId)
		)
		expect(
			ctx,
			"place_id",
			Record.placeId > 0 and Record.placeId == Ids.PLACE_ID,
			"place " .. tostring(Record.placeId)
		)
		expect(
			ctx,
			"product_id",
			Record.productId > 0 and Record.productId == Ids.COIN_PACK_PRODUCT_ID,
			"product " .. tostring(Record.productId)
		)
		expect(ctx, "not_released", Record.publicRelease == false, "publicRelease must be false")
		expect(ctx, "players_cannot_join", Record.playersCanJoin() == false, "players cannot join a private experience")
	end,
}
