# Live ops challenge solution

Starts from `m06-drone-wrench`.

Show this after you have tried.

Edit `challenges/live_ops_work.luau`. Old servers may stay up only when the saved field names are the same set. Order does not matter. Sharing `coins` is not enough.

```lua
local function has(list: { string }, name: string): boolean
	for _, field in list do
		if field == name then
			return true
		end
	end
	return false
end

function Work.safeToLeaveOldServers(oldFields: { string }, newFields: { string }): boolean
	if #oldFields ~= #newFields then
		return false
	end
	for _, field in newFields do
		if not has(oldFields, field) then
			return false
		end
	end
	return true
end
```

The current shape is `coins`, `speedOwned`, `sessionJob`, `sessionAt`.

```lua
local challenge = require(game.ReplicatedStorage.GameTests.challenges["live-ops"])
challenge.run(nil)
```

Passes: `same_shape`, `new_required_field`, `old_extra_field`, `coins_is_not_enough`, `order_does_not_matter`, `empty_rejected`.
