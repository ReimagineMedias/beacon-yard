# State and replication level 3: diffs, snapshots and a client store

Starts from `m14-ship`.

The check is `challenges/state-and-replication.luau`. It is not part of the default suite. It works on plain tables, so it needs no place and no change to `src/`. Edit `challenges/work/player_state.luau`, not the test.

It checks the rules a `PlayerState` service and its client store need: a diff that sends only what changed (with full dotted paths, remove ops and sorted output), an apply that turns the old state into the new one for any diff, ops that are safe to send through a RemoteEvent, and a client store that starts from a snapshot, applies numbered diffs in order, ignores old ones, reports a gap instead of guessing, and tells listeners only about the key they asked for.

## Solution

`work/player_state.luau`

```lua
local State = {}

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end

local function walk(old: { [string]: any }, new: { [string]: any }, prefix: string, ops: { Op })
	for key, newValue in new do
		local path = prefix .. key
		local oldValue = old[key]
		if type(oldValue) == "table" and type(newValue) == "table" then
			walk(oldValue, newValue, path .. ".", ops)
		elseif oldValue ~= newValue then
			table.insert(ops, { path = path, value = copy(newValue) })
		end
	end
	for key in old do
		if new[key] == nil then
			table.insert(ops, { path = prefix .. key, remove = true })
		end
	end
end

function State.diff(old: { [string]: any }, new: { [string]: any }): { Op }
	local ops = {}
	walk(old, new, "", ops)
	table.sort(ops, function(a: Op, b: Op)
		return a.path < b.path
	end)
	return ops
end

function State.apply(state: { [string]: any }, ops: { Op }): { [string]: any }
	for _, op in ops do
		local parts = string.split(op.path, ".")
		local node = state
		for i = 1, #parts - 1 do
			local child = node[parts[i]]
			if type(child) ~= "table" then
				child = {}
				node[parts[i]] = child
			end
			node = child
		end
		local last = parts[#parts]
		if op.remove then
			node[last] = nil
		else
			node[last] = copy(op.value)
		end
	end
	return state
end

function State.newStore(): Store
	local state: { [string]: any }? = nil
	local seq = 0
	local listeners: { [string]: { (value: any) -> () } } = {}
	local store = {}

	local function notify(before: { [string]: any }, after: { [string]: any })
		for key, fns in listeners do
			local changed = #State.diff({ v = before[key] }, { v = after[key] }) > 0
			if changed then
				for _, fn in table.clone(fns) do
					fn(after[key])
				end
			end
		end
	end

	function store.receive(_self: Store, message: Message): "applied" | "stale" | "gap"
		if message.kind == "snapshot" then
			if state ~= nil and message.seq <= seq then
				return "stale"
			end
			local before = state or {}
			state = copy(message.state or {})
			seq = message.seq
			notify(before, state :: any)
			return "applied"
		end
		if state == nil then
			return "gap"
		end
		if message.seq <= seq then
			return "stale"
		end
		if message.seq ~= seq + 1 then
			return "gap"
		end
		local before = copy(state)
		State.apply(state :: any, message.ops or {})
		seq = message.seq
		notify(before, state :: any)
		return "applied"
	end

	function store.get(_self: Store, path: string): any
		local node: any = state
		for _, part in string.split(path, ".") do
			if type(node) ~= "table" then
				return nil
			end
			node = node[part]
		end
		return node
	end

	function store.subscribe(_self: Store, key: string, fn: (value: any) -> ()): () -> ()
		local fns = listeners[key]
		if fns == nil then
			fns = {}
			listeners[key] = fns
		end
		table.insert(fns, fn)
		return function()
			local index = table.find(fns, fn)
			if index ~= nil then
				table.remove(fns, index)
			end
		end
	end

	return store :: any
end

return State
```

`diff` walks both tables at once. When both sides hold a table it goes inside, so changing one setting sends `settings.LargeText`, not the whole settings table. Keys that disappeared become remove ops. A remove op leaves `value` out instead of setting it to `nil`, so the op is a plain dictionary with string keys, which is what a RemoteEvent carries safely; the whole message is an array of such dictionaries, never a mixed table. Values are copied, so a later change to the server's state cannot reach into a message that is already built. Sorting by path makes the output the same every time, which keeps tests and logs readable.

The store refuses to guess. RemoteEvents are reliable and ordered, but a late joiner's snapshot and the diffs fired around the same moment can still cross, and a message can be dropped when no handler is connected and the queue is full. A seq number at or below the last one is stale; one that skips ahead means something was missed, so the store changes nothing and the client asks the server for a fresh snapshot. Listeners are keyed by top-level field, so the HUD's coin label does not re-render when the player toggles Large text.

Passes: `diff_none`, `diff_changed`, `diff_nested`, `diff_add_remove`, `diff_sorted`, `round_trip`, `ops_remote_safe`, `diff_copies_values`, `store_needs_snapshot`, `store_snapshot`, `store_snapshot_copied`, `store_next_diff`, `store_stale`, `store_gap`, `store_subscribe`, `store_unsubscribe`, `store_resync`.
