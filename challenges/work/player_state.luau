--!strict

-- Starts from m14-ship.
-- Learner file. The pure rules behind one server-owned state per player,
-- sent to the client as small diffs.
--   diff(old, new): the ops that turn old into new, sorted by path.
--     A path joins nested keys with dots: "settings.LargeText".
--     When both sides hold a table at a key, compare inside it.
--     A changed or added key is { path = ..., value = <a copy of the new value> }.
--     A key that new no longer has is { path = ..., remove = true }, with no value.
--     Equal states give an empty list.
--   apply(state, ops): change state in place so it matches, creating
--     tables on the way to a nested path, and return it. Store copies of
--     table values, never the op's own table.
--   newStore(): the client's copy of its state.
--     store:receive(message) takes { kind = "snapshot", seq, state } or
--     { kind = "diff", seq, ops } and returns:
--       "applied" for a snapshot newer than what it has (it keeps its own
--       copy), or for the diff whose seq is exactly one more than the last;
--       "stale" for anything with a seq it has already passed;
--       "gap" for a diff that skips a number, or any diff before the first
--       snapshot. A stale or gap message changes nothing.
--     store:get(path) reads a value by dotted path (nil when missing).
--     store:subscribe(key, fn) calls fn(newValue) after an applied message
--     changes that top-level key, and returns a function that unsubscribes.
-- Do not edit state-and-replication.luau.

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

function State.diff(_old: { [string]: any }, _new: { [string]: any }): { Op }
	return {}
end

function State.apply(state: { [string]: any }, _ops: { Op }): { [string]: any }
	return state
end

function State.newStore(): Store
	local store = {} :: any
	function store.receive(_self: Store, _message: Message): "applied" | "stale" | "gap"
		return "stale"
	end
	function store.get(_self: Store, _path: string): any
		return nil
	end
	function store.subscribe(_self: Store, _key: string, _fn: (value: any) -> ()): () -> ()
		return function() end
	end
	return store
end

return State
