# Lifetimes and leaks level 3: a Signal, a cleanup scope and a leak test

Starts from `m14-ship`.

The check is `challenges/lifetimes-and-leaks.luau`. It is not part of the default suite. Its players are plain tables, so it needs no place and no change to `src/`. Edit `challenges/work/player_scope.luau`, not the test.

It checks a Signal (order, Disconnect, Once, and changes made while it fires), a cleanup scope that cleans newest first and can track a table key, one scope per player, and then a leak test: 200 fake players join a fake `CombatService` that keeps a `lastSwing` map, a hit map and a `CharacterAdded` connection per player, and every fifth player leaves while others are still joining. After everyone has left, both maps must be empty and every connection gone.

## Solution

`work/player_scope.luau`

```lua
local M = {}

function M.newSignal(): Signal
	local handlers: { { fn: (...any) -> (), conn: Connection } } = {}
	local signal = {}

	function signal.Connect(_self: Signal, fn: (...any) -> ()): Connection
		local conn = { Connected = true } :: any
		local entry = { fn = fn, conn = conn }
		function conn.Disconnect(c: Connection)
			if not c.Connected then
				return
			end
			c.Connected = false
			local index = table.find(handlers, entry)
			if index ~= nil then
				table.remove(handlers, index)
			end
		end
		table.insert(handlers, entry)
		return conn
	end

	function signal.Once(self: Signal, fn: (...any) -> ()): Connection
		local conn: Connection
		conn = self:Connect(function(...)
			conn:Disconnect()
			fn(...)
		end)
		return conn
	end

	function signal.Fire(_self: Signal, ...: any)
		-- A copy, so handlers connected during this Fire wait for the next one.
		for _, entry in table.clone(handlers) do
			if entry.conn.Connected then
				entry.fn(...)
			end
		end
	end

	function signal.ConnectionCount(_self: Signal): number
		return #handlers
	end

	return signal :: any
end

local function cleanItem(item: any)
	if type(item) == "function" then
		item()
	elseif type(item) == "table" or type(item) == "userdata" then
		if item.Disconnect ~= nil then
			item:Disconnect()
		elseif item.Destroy ~= nil then
			item:Destroy()
		elseif item.Clean ~= nil then
			item:Clean()
		end
	end
end

function M.newScope(): Scope
	local items: { any } = {}
	local scope = {}

	function scope.Add(_self: Scope, item: any): any
		table.insert(items, item)
		return item
	end

	function scope.Connect(self: Scope, signal: Signal, fn: (...any) -> ()): Connection
		return self:Add(signal:Connect(fn))
	end

	function scope.Track(self: Scope, map: { [any]: any }, key: any, value: any)
		map[key] = value
		self:Add(function()
			map[key] = nil
		end)
	end

	function scope.Clean(_self: Scope)
		while #items > 0 do
			local item = table.remove(items)
			cleanItem(item)
		end
	end

	function scope.Count(_self: Scope): number
		return #items
	end

	return scope :: any
end

function M.newPlayerScopes(): PlayerScopes
	local scopes: { [any]: Scope } = {}
	local registry = {}

	function registry.For(_self: PlayerScopes, player: any): Scope
		local scope = scopes[player]
		if scope == nil then
			scope = M.newScope()
			scopes[player] = scope
		end
		return scope
	end

	function registry.Release(_self: PlayerScopes, player: any)
		local scope = scopes[player]
		if scope == nil then
			return
		end
		scopes[player] = nil
		scope:Clean()
	end

	function registry.Count(_self: PlayerScopes): number
		local n = 0
		for _ in scopes do
			n += 1
		end
		return n
	end

	return registry :: any
end

return M
```

`Fire` loops over a copy of the handler list, so a handler that connects another one does not change the loop it is in, and it checks `Connected` before each call, so a handler disconnected earlier in the same `Fire` is skipped. `Once` disconnects before calling, so a handler that fires the signal again cannot run twice.

The scope cleans newest first because later items often depend on earlier ones: a connection added after the part it listens to should be cut before the part is destroyed. RbxUtil's Trove 1.8.0 cleans in the order items were added and runs cleanup functions with `task.spawn`, so code written for it must not depend on order. `Track` is the habit that fixes `CombatService.lastSwing`: the line that writes a per-player key also registers the line that clears it, so the two cannot drift apart.

`Release` forgets the scope before cleaning it, so a cleanup that runs `For(player)` again (for example a late callback) gets a fresh, empty scope instead of reviving the old one.

Passes: `signal_fires_in_order`, `signal_connected_flag`, `signal_disconnect_twice`, `signal_once`, `signal_changes_during_fire`, `scope_add_returns_item`, `scope_cleans_in_reverse`, `scope_empties`, `scope_clean_twice`, `scope_track`, `player_scope_reused`, `player_scope_released`, `leak_peak_seen`, `leak_tables_empty`, `leak_connections_gone`, `leak_scopes_gone`.
