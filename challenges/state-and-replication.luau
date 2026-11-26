--!strict

-- Starts from m14-ship.
-- Level 3 check for the State and replication lesson: the pure rules of
-- server-owned state sent as diffs. diff and apply must round-trip, and a
-- client store must take a snapshot, then numbered diffs, ignore old ones
-- and notice a missing one. Plain tables only, so it needs no place.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("state-and-replication") (see challenges/README.md).
-- It reads only work/player_state.luau.

type Op = {
	path: string,
	value: any,
	remove: boolean?,
}

type Message = {
	kind: "snapshot" | "diff",
	seq: number,
	state: { [string]: any }?,
	ops: { Op }?,
}

type Store = {
	receive: (self: Store, message: Message) -> "applied" | "stale" | "gap",
	get: (self: Store, path: string) -> any,
	subscribe: (self: Store, key: string, fn: (value: any) -> ()) -> () -> (),
}

local State = require(script.Parent:WaitForChild("work"):WaitForChild("player_state")) :: {
	diff: (old: { [string]: any }, new: { [string]: any }) -> { Op },
	apply: (state: { [string]: any }, ops: { Op }) -> { [string]: any },
	newStore: () -> Store,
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

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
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

local function describe(ops: { Op }): string
	local parts = {}
	for _, op in ops do
		if op.remove then
			table.insert(parts, "-" .. op.path)
		else
			table.insert(parts, op.path .. "=" .. tostring(op.value))
		end
	end
	return table.concat(parts, " ")
end

-- A Beacon Yard player's state as the PlayerState service would hold it.
local function yardState(): { [string]: any }
	return {
		coins = 100,
		round = { phase = "Idle", endsAt = 0 },
		settings = { ReducedMotion = false, LargeText = false },
		items = { Speed = true },
	}
end

local function run(ctx: ChallengeCtx?)
	local base = yardState()
	expect(ctx, "diff_none", #State.diff(base, yardState()) == 0, "two equal states give no ops")

	local paid = yardState()
	paid.coins = 105
	expect(
		ctx,
		"diff_changed",
		describe(State.diff(base, paid)) == "coins=105",
		"a coin pickup is one op, got " .. describe(State.diff(base, paid))
	)

	local larger = yardState()
	larger.settings.LargeText = true
	expect(
		ctx,
		"diff_nested",
		describe(State.diff(base, larger)) == "settings.LargeText=true",
		"a nested change names its full path, got " .. describe(State.diff(base, larger))
	)

	local shield = yardState()
	shield.items.Shield = 1
	local noSpeed = yardState()
	noSpeed.items.Speed = nil
	local removeOps = State.diff(base, noSpeed)
	expect(
		ctx,
		"diff_add_remove",
		describe(State.diff(base, shield)) == "items.Shield=1" and describe(removeOps) == "-items.Speed",
		"an added key sets it and a missing key is a remove op, got "
			.. describe(State.diff(base, shield))
			.. " / "
			.. describe(removeOps)
	)

	local drill = yardState()
	drill.round = { phase = "Active", endsAt = 1040 }
	drill.coins = 90
	drill.items.Shield = 1
	expect(
		ctx,
		"diff_sorted",
		describe(State.diff(base, drill)) == "coins=90 items.Shield=1 round.endsAt=1040 round.phase=Active",
		"ops come sorted by path, got " .. describe(State.diff(base, drill))
	)

	local cases = {
		{ base, drill },
		{ base, noSpeed },
		{ { coins = 5 }, { coins = 5, items = { Speed = true, Shield = 1 } } },
		{ { items = { Speed = true } }, { items = 3 } },
		{ { items = 3 }, { items = { Speed = true } } },
	}
	local roundTripOk, failedAt = true, 0
	for i, case in cases do
		local result = State.apply(copy(case[1]), State.diff(case[1], case[2]))
		if not same(result, case[2]) then
			roundTripOk, failedAt = false, i
			break
		end
	end
	expect(ctx, "round_trip", roundTripOk, "apply(old, diff(old, new)) must equal new, failed case " .. failedAt)

	local safe = true
	for _, op in State.diff(base, drill) do
		for key in op :: any do
			if key ~= "path" and key ~= "value" and key ~= "remove" then
				safe = false
			end
		end
		if op.remove ~= true and op.value == nil then
			safe = false
		end
	end
	for _, op in removeOps do
		if op.remove ~= true then
			safe = false
		end
	end
	expect(
		ctx,
		"ops_remote_safe",
		safe,
		"each op holds only path, value and remove, and only a remove op may leave value out"
	)

	local fresh = { coins = 5 }
	local bought = { coins = 5, items = { Speed = true } }
	local boughtOps = State.diff(fresh, bought)
	bought.items.Speed = false
	expect(
		ctx,
		"diff_copies_values",
		#boughtOps == 1 and type(boughtOps[1].value) == "table" and boughtOps[1].value.Speed == true,
		"an op holds a copy of a table value, so later changes to the state do not leak into it"
	)
	local ops = State.diff(base, paid)

	-- The client store: a late joiner.
	local store = State.newStore()
	expect(
		ctx,
		"store_needs_snapshot",
		store:receive({ kind = "diff", seq = 4, ops = ops }) == "gap" and store:get("coins") == nil,
		"a diff before any snapshot has nothing to apply to"
	)
	local snapshot = yardState()
	snapshot.round = { phase = "Active", endsAt = 1040 }
	expect(
		ctx,
		"store_snapshot",
		store:receive({ kind = "snapshot", seq = 7, state = snapshot }) == "applied"
			and store:get("round.phase") == "Active",
		"a snapshot sets the whole state: a player who joins mid-drill sees Active"
	)
	snapshot.coins = 1
	expect(ctx, "store_snapshot_copied", store:get("coins") == 100, "the store keeps its own copy of the snapshot")

	local seen = {}
	local stop = store:subscribe("coins", function(value: any)
		table.insert(seen, value)
	end)
	expect(
		ctx,
		"store_next_diff",
		store:receive({ kind = "diff", seq = 8, ops = { { path = "coins", value = 105 } } }) == "applied"
			and store:get("coins") == 105,
		"the diff right after the snapshot applies"
	)
	expect(
		ctx,
		"store_stale",
		store:receive({ kind = "diff", seq = 6, ops = { { path = "coins", value = 1 } } }) == "stale"
			and store:get("coins") == 105,
		"a diff older than the snapshot is ignored"
	)
	expect(
		ctx,
		"store_gap",
		store:receive({ kind = "diff", seq = 10, ops = { { path = "coins", value = 115 } } }) == "gap"
			and store:get("coins") == 105,
		"a skipped number means a lost diff: report a gap and change nothing"
	)
	store:receive({ kind = "diff", seq = 9, ops = { { path = "settings.LargeText", value = true } } })
	expect(
		ctx,
		"store_subscribe",
		#seen == 1 and seen[1] == 105,
		"a coins listener hears the coins change only, heard " .. #seen
	)
	stop()
	store:receive({ kind = "diff", seq = 10, ops = { { path = "coins", value = 115 } } })
	expect(ctx, "store_unsubscribe", #seen == 1, "after unsubscribing the listener hears nothing")
	expect(
		ctx,
		"store_resync",
		store:receive({ kind = "snapshot", seq = 12, state = drill }) == "applied" and store:get("coins") == 90,
		"a newer snapshot replaces the state after a gap"
	)

	print("TEST SUITE DONE")
end

return {
	name = "state-and-replication",
	milestone = "m14-ship",
	run = run,
}
