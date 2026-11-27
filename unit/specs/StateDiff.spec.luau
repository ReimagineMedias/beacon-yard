--!strict

-- The rules of one server-owned state sent as diffs: diff and apply must
-- round-trip, ops must be safe to send through a RemoteEvent, and the
-- client store takes a snapshot, then numbered diffs, ignores old ones and
-- reports a gap. These are the checks of the state-and-replication
-- challenge, run against the module the game uses, plus the one rule the
-- game adds: an array is one leaf.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local State = require(ReplicatedStorage.Shared.StateDiff)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

type Op = State.Op

local function describeOps(ops: { Op }): string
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

local function drillState(): { [string]: any }
	local drill = yardState()
	drill.round = { phase = "Active", endsAt = 1040 }
	drill.coins = 90
	drill.items.Shield = 1
	return drill
end

describe("State.diff", function()
	it("gives no ops for two equal states", function()
		expect(#State.diff(yardState(), yardState())).toBe(0)
	end)

	it("makes a coin pickup one op", function()
		local paid = yardState()
		paid.coins = 105
		expect(describeOps(State.diff(yardState(), paid))).toBe("coins=105")
	end)

	it("names the full path of a nested change", function()
		local larger = yardState()
		larger.settings.LargeText = true
		expect(describeOps(State.diff(yardState(), larger))).toBe("settings.LargeText=true")
	end)

	it("sets an added key and removes a missing one", function()
		local shield = yardState()
		shield.items.Shield = 1
		local noSpeed = yardState()
		noSpeed.items.Speed = nil
		expect(describeOps(State.diff(yardState(), shield))).toBe("items.Shield=1")
		expect(describeOps(State.diff(yardState(), noSpeed))).toBe("-items.Speed")
	end)

	it("sorts the ops by path", function()
		expect(describeOps(State.diff(yardState(), drillState()))).toBe(
			"coins=90 items.Shield=1 round.endsAt=1040 round.phase=Active"
		)
	end)

	it("holds only path, value and remove, and a value except on a remove op", function()
		local noSpeed = yardState()
		noSpeed.items.Speed = nil
		for _, op in State.diff(yardState(), drillState()) do
			for key in (op :: unknown) :: { [string]: unknown } do
				expect(key == "path" or key == "value" or key == "remove").toBe(true)
			end
			expect(op.value).never.toBeNil()
		end
		for _, op in State.diff(yardState(), noSpeed) do
			expect(op.remove).toBe(true)
			expect(op.value).toBeNil()
		end
	end)

	it("copies a table value, so later changes to the state do not leak in", function()
		local fresh = { coins = 5 }
		local bought = { coins = 5, items = { Speed = true } }
		local ops = State.diff(fresh, bought)
		bought.items.Speed = false
		expect(#ops).toBe(1)
		expect(ops[1].value.Speed).toBe(true)
	end)

	it("replaces an array whole", function()
		local old = { quests = { { id = "a", progress = 1 } } }
		local new = { quests = { { id = "a", progress = 2 } } }
		local ops = State.diff(old, new)
		expect(#ops).toBe(1)
		expect(ops[1].path).toBe("quests")
		expect(ops[1].value[1].progress).toBe(2)
		expect(#State.diff(old, { quests = { { id = "a", progress = 1 } } })).toBe(0)
		expect(#State.diff({ quests = {} }, { quests = { { id = "a" } } })).toBe(1)
		expect(#State.diff({ quests = { { id = "a" } } }, { quests = {} })).toBe(1)
	end)
end)

describe("State.apply", function()
	it("turns the old state into the new one for any diff", function()
		local drill = drillState()
		local noSpeed = yardState()
		noSpeed.items.Speed = nil
		local cases: { { { [string]: any } } } = {
			{ yardState(), drill },
			{ yardState(), noSpeed },
			{ { coins = 5 }, { coins = 5, items = { Speed = true, Shield = 1 } } },
			{ { items = { Speed = true } }, { items = 3 } },
			{ { items = 3 }, { items = { Speed = true } } },
			{ { quests = {} }, { quests = { { id = "a" } } } },
		}
		for _, case in cases do
			local old, new = case[1], case[2]
			local result = State.apply(State.copy(old), State.diff(old, new))
			expect(#State.diff(result, new)).toBe(0)
			expect(#State.diff(new, result)).toBe(0)
		end
	end)

	it("creates the tables on the way to a nested path", function()
		local state = State.apply({}, { { path = "settings.LargeText", value = true } })
		expect(state.settings.LargeText).toBe(true)
	end)

	it("deletes a key on a remove op", function()
		local state = State.apply({ items = { Speed = true } }, { { path = "items.Speed", remove = true } })
		expect(state.items.Speed).toBeNil()
	end)
end)

describe("State.newStore", function()
	it("has nothing to apply a diff to before the first snapshot", function()
		local store = State.newStore()
		local result = store:receive({ kind = "diff", seq = 4, ops = { { path = "coins", value = 105 } } })
		expect(result).toBe("gap")
		expect(store:get("coins")).toBeNil()
	end)

	it("sets the whole state from a snapshot, so a late joiner sees Active", function()
		local store = State.newStore()
		local snapshot = yardState()
		snapshot.round = { phase = "Active", endsAt = 1040 }
		expect(store:receive({ kind = "snapshot", seq = 7, state = snapshot })).toBe("applied")
		expect(store:get("round.phase")).toBe("Active")
		expect(store:get("round.endsAt")).toBe(1040)
		snapshot.coins = 1
		expect(store:get("coins")).toBe(100)
	end)

	it("applies the next numbered diff, ignores an old one and reports a gap", function()
		local store = State.newStore()
		store:receive({ kind = "snapshot", seq = 7, state = yardState() })
		expect(store:receive({ kind = "diff", seq = 8, ops = { { path = "coins", value = 105 } } })).toBe("applied")
		expect(store:get("coins")).toBe(105)
		expect(store:receive({ kind = "diff", seq = 6, ops = { { path = "coins", value = 1 } } })).toBe("stale")
		expect(store:receive({ kind = "diff", seq = 8, ops = { { path = "coins", value = 1 } } })).toBe("stale")
		expect(store:get("coins")).toBe(105)
		expect(store:receive({ kind = "diff", seq = 10, ops = { { path = "coins", value = 115 } } })).toBe("gap")
		expect(store:get("coins")).toBe(105)
	end)

	it("replaces the state with a newer snapshot after a gap", function()
		local store = State.newStore()
		store:receive({ kind = "snapshot", seq = 7, state = yardState() })
		store:receive({ kind = "diff", seq = 10, ops = { { path = "coins", value = 115 } } })
		expect(store:receive({ kind = "snapshot", seq = 12, state = drillState() })).toBe("applied")
		expect(store:get("coins")).toBe(90)
		expect(store:receive({ kind = "snapshot", seq = 12, state = yardState() })).toBe("stale")
	end)

	it("tells a listener about its own top-level key only", function()
		local store = State.newStore()
		store:receive({ kind = "snapshot", seq = 7, state = yardState() })
		local seen: { number } = {}
		local stop = store:subscribe("coins", function(value: number)
			table.insert(seen, value)
		end)
		store:receive({ kind = "diff", seq = 8, ops = { { path = "coins", value = 105 } } })
		store:receive({ kind = "diff", seq = 9, ops = { { path = "settings.LargeText", value = true } } })
		expect(#seen).toBe(1)
		expect(seen[1]).toBe(105)
		stop()
		store:receive({ kind = "diff", seq = 10, ops = { { path = "coins", value = 115 } } })
		expect(#seen).toBe(1)
	end)
end)
