--!strict

-- The finished version of the State and replication challenge module, now
-- used by the game. It holds the pure rules behind one server-owned state
-- per player, sent to the client as small diffs.
--   diff(old, new): the ops that turn old into new, sorted by path.
--     A path joins nested keys with dots: "settings.LargeText".
--     When both sides hold a table at a key, compare inside it.
--     A changed or added key is { path = ..., value = <a copy of the new value> }.
--     A key that new no longer has is { path = ..., remove = true }, with no value.
--     Equal states give an empty list.
--   apply(state, ops): change state in place so it matches, creating
--     tables on the way to a nested path, and return it.
--   newStore(): the client's copy of its state.
--     store:receive(message) takes { kind = "snapshot", seq, state } or
--     { kind = "diff", seq, ops } and returns "applied", "stale" or "gap".
--     store:get(path) reads a value by dotted path (nil when missing).
--     store:subscribe(key, fn) calls fn(newValue) after an applied message
--     changes that top-level key, and returns a function that unsubscribes.
--
-- Two additions to the challenge version. A table with integer keys (the
-- quest list) counts as one leaf: it is compared deeply and replaced
-- whole, because a dotted path cannot name an array slot. And State.copy,
-- the deep copy the module already used, is exported so the server and
-- the client store do not each write another.

export type Op = {
	path: string,
	value: any,
	remove: boolean?,
}

export type Message = {
	kind: "snapshot" | "diff",
	seq: number,
	state: { [string]: any }?,
	ops: { Op }?,
}

export type Store = {
	receive: (self: Store, message: Message) -> "applied" | "stale" | "gap",
	get: (self: Store, path: string) -> any,
	subscribe: (self: Store, key: string, fn: (value: any) -> ()) -> () -> (),
}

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

-- A table whose first key is a number is an array.
local function isArray(value: { [any]: any }): boolean
	local firstKey = next(value)
	return type(firstKey) == "number"
end

local function equal(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not equal(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function walk(old: { [string]: any }, new: { [string]: any }, prefix: string, ops: { Op })
	for key, newValue in new do
		local path = prefix .. key
		local oldValue = old[key]
		if type(oldValue) == "table" and type(newValue) == "table" and not (isArray(oldValue) or isArray(newValue)) then
			walk(oldValue, newValue, path .. ".", ops)
		elseif not equal(oldValue, newValue) then
			table.insert(ops, { path = path, value = copy(newValue) })
		end
	end
	for key in old do
		if new[key] == nil then
			table.insert(ops, { path = prefix .. key, remove = true })
		end
	end
end

State.copy = copy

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
