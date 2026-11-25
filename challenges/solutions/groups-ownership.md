# Groups and ownership, level 3: the handover checklist

Starts from `m14-ship`.

The check is `challenges/groups-ownership.luau`. It is not part of the default suite. You edit `challenges/work/group_handover.luau`. It needs no group, no Robux and no transfer: it checks the decisions a team makes before and after it moves a game into a group.

```lua
require(game.ReplicatedStorage.GameTests.challenges["groups-ownership"]).run(nil)
```

- `animation_moves`, `owned_by_group_ok`, `owner_kind_matters`: an animation the new owner does not own is re-published with the group as Creator. User 77 and group 77 are different owners.
- `builtin_ok`, `open_mesh_ok`: `rbxasset://` files ship with Roblox, and any game may use an Open Use mesh, image or decal.
- `restricted_mesh_check`, `audio_check`: Restricted images, decals and meshes, and uploaded audio, need the game's permission. Look at the game's **Configurations > Permissions** page after the transfer.
- `package_and_module_move`: the transfer docs ask you to upload private ModuleScripts and InsertService assets to the group first, and to recreate packages owned by a user.
- `plan_sorted`: the two lists a team works through, sorted.
- `two_step_needed`, `two_step_not_needed`: five permissions need two-step verification before you can grant them.
- `smallest_role`, `smallest_role_tie_and_none`: give a deploy account the role with the fewest permissions that still lets it publish.
- `key_active`, `key_auto_expired`, `key_expired`, `key_revoked`, `key_disabled_first`: the statuses the API Keys page shows. The order of the checks is this file's choice; the docs list the statuses, not a precedence.

The stock file says "ok" to every asset, never needs two-step, picks the first role and calls every key Active. It fails 13 of the 18 checks.

## Sketch

`work/group_handover.luau`

```lua
local MOVE_KINDS = { Animation = true, Package = true, Module = true }
local OPEN_KINDS = { Mesh = true, Image = true, Decal = true }

function Handover.action(asset: Asset, newOwner: Owner): string
	if asset.kind == "BuiltIn" then
		return "ok"
	end
	local owner = asset.owner
	if owner ~= nil and owner.kind == newOwner.kind and owner.id == newOwner.id then
		return "ok"
	end
	if MOVE_KINDS[asset.kind] then
		return "move"
	end
	if OPEN_KINDS[asset.kind] and asset.openUse then
		return "ok"
	end
	return "check"
end

function Handover.plan(assets: { Asset }, newOwner: Owner): { move: { string }, check: { string } }
	local move: { string } = {}
	local check: { string } = {}
	for _, asset in assets do
		local action = Handover.action(asset, newOwner)
		if action == "move" then
			table.insert(move, asset.name)
		elseif action == "check" then
			table.insert(check, asset.name)
		end
	end
	table.sort(move)
	table.sort(check)
	return { move = move, check = check }
end

function Handover.needsTwoStep(permissions: { string }): boolean
	for _, permission in permissions do
		if table.find(Handover.TWO_STEP_PERMISSIONS, permission) then
			return true
		end
	end
	return false
end

function Handover.smallestRole(roles: { Role }, needs: { string }): string?
	local best: Role? = nil
	for _, role in roles do
		local hasAll = true
		for _, need in needs do
			if not table.find(role.permissions, need) then
				hasAll = false
				break
			end
		end
		if hasAll then
			local current = best
			if
				current == nil
				or #role.permissions < #current.permissions
				or (#role.permissions == #current.permissions and role.rank < current.rank)
			then
				best = role
			end
		end
	end
	return if best then best.name else nil
end

function Handover.keyStatus(key: ApiKey, now: number): string
	if not key.enabled then
		return "Disabled"
	end
	if key.groupKey and not key.creatorHasAccess then
		return "Revoked"
	end
	local expiresAt = key.expiresAt
	if expiresAt ~= nil and now >= expiresAt then
		return "Expired"
	end
	if now - key.lastActivityAt >= Handover.AUTO_EXPIRE_SECONDS then
		return "Auto-Expired"
	end
	return "Active"
end
```

Run `plan` on Beacon Yard's own list before a real transfer: the wrench swing (`Ids.WRENCH_SWING_ANIMATION`) is an Animation and moves; the meshes and texture maps are fine if they are Open Use and need a check if you turned on Asset Privacy before uploading them; the sounds in `Config.luau` are `rbxasset://` files and need nothing.
