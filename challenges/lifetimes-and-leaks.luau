--!strict

-- Starts from m14-ship.
-- Level 3 check for the Lifetimes and leaks lesson: a Signal, a cleanup
-- scope and one scope per player, then a leak test that joins and removes
-- 200 fake players. Fake players are plain tables, so it needs no place.
-- Not part of the default suite. Run it with
-- RunGameTests:Invoke("lifetimes-and-leaks") (see challenges/README.md).
-- It reads only work/player_scope.luau.

type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Connection,
	Once: (self: Signal, fn: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	ConnectionCount: (self: Signal) -> number,
}

type Scope = {
	Add: (self: Scope, item: any) -> any,
	Connect: (self: Scope, signal: Signal, fn: (...any) -> ()) -> Connection,
	Track: (self: Scope, map: { [any]: any }, key: any, value: any) -> (),
	Clean: (self: Scope) -> (),
	Count: (self: Scope) -> number,
}

type PlayerScopes = {
	For: (self: PlayerScopes, player: any) -> Scope,
	Release: (self: PlayerScopes, player: any) -> (),
	Count: (self: PlayerScopes) -> number,
}

local Lifetimes = require(script.Parent:WaitForChild("work"):WaitForChild("player_scope")) :: {
	newSignal: () -> Signal,
	newScope: () -> Scope,
	newPlayerScopes: () -> PlayerScopes,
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

local function size(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function run(ctx: ChallengeCtx?)
	-- Signal
	local signal = Lifetimes.newSignal()
	local log = {}
	local a = signal:Connect(function(value: number)
		table.insert(log, "a" .. value)
	end)
	signal:Connect(function(value: number)
		table.insert(log, "b" .. value)
	end)
	signal:Fire(1)
	a:Disconnect()
	signal:Fire(2)
	expect(
		ctx,
		"signal_fires_in_order",
		table.concat(log, " ") == "a1 b1 b2",
		"handlers run in connect order and a disconnected one stops, got " .. table.concat(log, " ")
	)
	expect(
		ctx,
		"signal_connected_flag",
		a.Connected == false and signal:ConnectionCount() == 1,
		"Disconnect sets Connected to false and removes the handler"
	)
	a:Disconnect()
	expect(ctx, "signal_disconnect_twice", signal:ConnectionCount() == 1, "a second Disconnect does nothing")

	local onceCount = 0
	signal:Once(function()
		onceCount += 1
	end)
	signal:Fire(3)
	signal:Fire(4)
	expect(ctx, "signal_once", onceCount == 1, "Once runs one time, ran " .. onceCount)

	local mid = Lifetimes.newSignal()
	local order = {}
	local second: Connection
	mid:Connect(function()
		table.insert(order, "first")
		second:Disconnect()
		mid:Connect(function()
			table.insert(order, "late")
		end)
	end)
	second = mid:Connect(function()
		table.insert(order, "second")
	end)
	mid:Fire()
	expect(
		ctx,
		"signal_changes_during_fire",
		table.concat(order, " ") == "first",
		"a handler disconnected mid-Fire does not run, and one connected mid-Fire waits, got "
			.. table.concat(order, " ")
	)

	-- Scope
	local scope = Lifetimes.newScope()
	local cleaned = {}
	local fakeInstance = {
		Destroy = function()
			table.insert(cleaned, "instance")
		end,
	}
	scope:Add(fakeInstance)
	local conn = scope:Connect(signal, function() end)
	scope:Add(function()
		table.insert(cleaned, "function")
	end)
	local returned = scope:Add(fakeInstance)
	expect(ctx, "scope_add_returns_item", returned == fakeInstance, "Add returns what it was given")
	scope:Clean()
	expect(
		ctx,
		"scope_cleans_in_reverse",
		table.concat(cleaned, " ") == "instance function instance" and conn.Connected == false,
		"Clean runs the newest item first and disconnects connections, got " .. table.concat(cleaned, " ")
	)
	expect(ctx, "scope_empties", scope:Count() == 0, "after Clean the scope holds nothing")
	scope:Clean()
	expect(ctx, "scope_clean_twice", #cleaned == 3, "a second Clean does nothing")

	local map: { [any]: number } = {}
	local tracked = Lifetimes.newScope()
	tracked:Track(map, "p1", 5)
	local before = map.p1
	tracked:Clean()
	expect(ctx, "scope_track", before == 5 and map.p1 == nil, "Track sets the key now and clears it on Clean")

	-- One scope per player
	local registry = Lifetimes.newPlayerScopes()
	local p = { Name = "YardTester1" }
	expect(ctx, "player_scope_reused", registry:For(p) == registry:For(p), "For returns the same scope for one player")
	registry:Release(p)
	registry:Release(p)
	expect(ctx, "player_scope_released", registry:Count() == 0, "Release cleans and forgets the scope, twice is safe")

	-- The leak test: 200 fake players join and leave a fake CombatService
	-- that keeps a lastSwing map and a CharacterAdded connection per player.
	local scopes = Lifetimes.newPlayerScopes()
	local lastSwing: { [any]: number } = {}
	local hits: { [any]: number } = {}
	local characterAdded = Lifetimes.newSignal()
	local baseline = characterAdded:ConnectionCount()
	local players = {}
	for i = 1, 200 do
		local player = { Name = "YardTester" .. i }
		table.insert(players, player)
		local s = scopes:For(player)
		s:Track(lastSwing, player, i)
		s:Track(hits, player, 0)
		s:Connect(characterAdded, function() end)
		-- Every fifth player leaves before the next one joins.
		if i % 5 == 0 then
			scopes:Release(table.remove(players, 1))
		end
	end
	local peak = size(lastSwing)
	for _, player in players do
		scopes:Release(player)
	end
	expect(ctx, "leak_peak_seen", peak == 160, "160 players are still in the yard before the rest leave, saw " .. peak)
	expect(
		ctx,
		"leak_tables_empty",
		size(lastSwing) == 0 and size(hits) == 0,
		"after 200 joins and leaves every per-player table is empty, left " .. size(lastSwing) .. " and " .. size(hits)
	)
	expect(
		ctx,
		"leak_connections_gone",
		characterAdded:ConnectionCount() == baseline,
		"every per-player connection is gone, left " .. (characterAdded:ConnectionCount() - baseline)
	)
	expect(ctx, "leak_scopes_gone", scopes:Count() == 0, "no player scope is left, found " .. scopes:Count())

	print("TEST SUITE DONE")
end

return {
	name = "lifetimes-and-leaks",
	milestone = "m14-ship",
	run = run,
}
