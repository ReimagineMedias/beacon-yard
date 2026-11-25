--!strict

-- Starts from m14-ship.
-- Level 3 check for the groups and ownership lesson. It reads only
-- work/group_handover.luau: which assets to re-own or check before a
-- transfer, which permissions need two-step verification, the smallest role
-- for a deploy account, and an API key's status. It needs no group, no
-- Robux and no transfer. Not part of the default suite.

type Owner = {
	kind: string,
	id: number,
}

type Asset = {
	name: string,
	kind: string,
	owner: Owner?,
	openUse: boolean,
}

type Role = {
	name: string,
	rank: number,
	permissions: { string },
}

type ApiKey = {
	enabled: boolean,
	expiresAt: number?,
	lastActivityAt: number,
	groupKey: boolean,
	creatorHasAccess: boolean,
}

local Handover = require(script.Parent:WaitForChild("work"):WaitForChild("group_handover")) :: {
	TWO_STEP_PERMISSIONS: { string },
	AUTO_EXPIRE_SECONDS: number,
	action: (asset: Asset, newOwner: Owner) -> string,
	plan: (assets: { Asset }, newOwner: Owner) -> { move: { string }, check: { string } },
	needsTwoStep: (permissions: { string }) -> boolean,
	smallestRole: (roles: { Role }, needs: { string }) -> string?,
	keyStatus: (key: ApiKey, now: number) -> string,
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

local function same(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

local function show(list: { string }): string
	return "{" .. table.concat(list, ", ") .. "}"
end

local function run(ctx: ChallengeCtx?)
	local me: Owner = { kind = "user", id = 11 }
	local crew: Owner = { kind = "group", id = 77 }
	-- A user and a group can share a number; the kind tells them apart.
	local crewUser: Owner = { kind = "user", id = 77 }

	local swing: Asset = { name = "WrenchSwing", kind = "Animation", owner = me, openUse = false }
	expect(
		ctx,
		"animation_moves",
		Handover.action(swing, crew) == "move",
		"a user-owned animation is re-published under the group"
	)
	expect(
		ctx,
		"owned_by_group_ok",
		Handover.action({ name = "WrenchSwing", kind = "Animation", owner = crew, openUse = false }, crew) == "ok",
		"an animation the group already owns needs nothing"
	)
	expect(
		ctx,
		"owner_kind_matters",
		Handover.action({ name = "WrenchSwing", kind = "Animation", owner = crewUser, openUse = false }, crew) == "move",
		"user 77 is not group 77"
	)
	expect(
		ctx,
		"builtin_ok",
		Handover.action({ name = "coin.ogg", kind = "BuiltIn", owner = nil, openUse = false }, crew) == "ok",
		"rbxasset:// files ship with Roblox and belong to nobody"
	)
	expect(
		ctx,
		"open_mesh_ok",
		Handover.action({ name = "DroneBody", kind = "Mesh", owner = me, openUse = true }, crew) == "ok",
		"any game may use an Open Use mesh"
	)
	expect(
		ctx,
		"restricted_mesh_check",
		Handover.action({ name = "DroneBody", kind = "Mesh", owner = me, openUse = false }, crew) == "check",
		"a Restricted mesh needs a permission check"
	)
	expect(
		ctx,
		"audio_check",
		Handover.action({ name = "Hum", kind = "Audio", owner = me, openUse = false }, crew) == "check",
		"uploaded audio is private to its owner until shared, so check the game's permission"
	)
	expect(
		ctx,
		"package_and_module_move",
		Handover.action({ name = "Lamp", kind = "Package", owner = me, openUse = false }, crew) == "move"
			and Handover.action({ name = "Tools", kind = "Module", owner = me, openUse = false }, crew) == "move",
		"user-owned packages and private modules are re-uploaded to the group before a transfer"
	)

	local assets: { Asset } = {
		{ name = "WrenchSwing", kind = "Animation", owner = me, openUse = false },
		{ name = "Hum", kind = "Audio", owner = me, openUse = false },
		{ name = "Beacon", kind = "Mesh", owner = me, openUse = true },
		{ name = "Concrete", kind = "Image", owner = me, openUse = false },
		{ name = "Lamp", kind = "Package", owner = me, openUse = false },
		{ name = "coin.ogg", kind = "BuiltIn", owner = nil, openUse = false },
	}
	local ok, plan = pcall(Handover.plan, assets, crew)
	expect(
		ctx,
		"plan_sorted",
		ok and same(plan.move, { "Lamp", "WrenchSwing" }) and same(plan.check, { "Concrete", "Hum" }),
		"expected move {Lamp, WrenchSwing} and check {Concrete, Hum}, got "
			.. (if ok then "move " .. show(plan.move) .. " and check " .. show(plan.check) else "an error")
	)

	expect(
		ctx,
		"two_step_needed",
		Handover.needsTwoStep({ "Edit experiences", "Manage and spend group revenue" }),
		"spending group revenue needs two-step verification"
	)
	expect(
		ctx,
		"two_step_not_needed",
		not Handover.needsTwoStep({ "Edit experiences", "Publish experiences", "Manage API keys" })
			and not Handover.needsTwoStep({}),
		"edit, publish and API keys are not on the two-step list"
	)

	local roles: { Role } = {
		{
			name = "Owner",
			rank = 255,
			permissions = { "Edit experiences", "Publish experiences", "Manage roles", "Manage API keys" },
		},
		{ name = "Lead", rank = 200, permissions = { "Edit experiences", "Publish experiences", "Manage API keys" } },
		{ name = "Deploy bot", rank = 50, permissions = { "Edit experiences", "Publish experiences" } },
		{ name = "Builder", rank = 40, permissions = { "Edit experiences" } },
		{ name = "Tester", rank = 10, permissions = { "Playtest experiences" } },
	}
	expect(
		ctx,
		"smallest_role",
		Handover.smallestRole(roles, { "Publish experiences" }) == "Deploy bot",
		"Deploy bot can publish with 2 permissions; Lead and Owner can too but hold more"
	)
	local tied: { Role } = {
		{ name = "High", rank = 90, permissions = { "Edit experiences" } },
		{ name = "Low", rank = 20, permissions = { "Edit experiences" } },
	}
	expect(
		ctx,
		"smallest_role_tie_and_none",
		Handover.smallestRole(tied, { "Edit experiences" }) == "Low"
			and Handover.smallestRole(roles, { "Manage webhooks for experiences" }) == nil,
		"a tie goes to the lower rank, and a permission nobody has gives nil"
	)

	local day = 24 * 60 * 60
	local now = 1000 * day
	local base: ApiKey =
		{ enabled = true, expiresAt = nil, lastActivityAt = now - day, groupKey = false, creatorHasAccess = true }
	local function with(changes: { [string]: unknown }): ApiKey
		local copy = table.clone(base) :: { [string]: unknown }
		for key, value in changes do
			copy[key] = value
		end
		return (copy :: unknown) :: ApiKey
	end
	expect(ctx, "key_active", Handover.keyStatus(base, now) == "Active", "a key used yesterday is Active")
	expect(
		ctx,
		"key_auto_expired",
		Handover.keyStatus(with({ lastActivityAt = now - 61 * day }), now) == "Auto-Expired"
			and Handover.keyStatus(with({ lastActivityAt = now - 59 * day }), now) == "Active",
		"60 days without use or an update expires a key; 59 days does not"
	)
	expect(
		ctx,
		"key_expired",
		Handover.keyStatus(with({ expiresAt = now - 1 }), now) == "Expired",
		"a key past its expiry date is Expired"
	)
	expect(
		ctx,
		"key_revoked",
		Handover.keyStatus(with({ groupKey = true, creatorHasAccess = false }), now) == "Revoked"
			and Handover.keyStatus(with({ groupKey = false, creatorHasAccess = false }), now) == "Active",
		"only a group key is Revoked when its creator loses access"
	)
	expect(
		ctx,
		"key_disabled_first",
		Handover.keyStatus(with({ enabled = false, expiresAt = now - 1 }), now) == "Disabled",
		"the toggle is checked first"
	)

	print("TEST SUITE DONE")
end

return {
	name = "groups-ownership",
	milestone = "m14-ship",
	run = run,
}
