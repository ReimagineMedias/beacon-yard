--!strict

-- Starts from m14-ship.
-- Learner file. Three small tools that keep a long-running server from
-- leaking memory as players join and leave.
--   newSignal(): an event of your own.
--     signal:Connect(fn) returns a connection with Connected = true and a
--     Disconnect method (a second Disconnect does nothing).
--     signal:Fire(...) calls every connected fn in the order they were
--     connected. A fn disconnected during a Fire, before its turn, does not
--     run; a fn connected during a Fire waits for the next Fire.
--     signal:Once(fn) runs fn on the next Fire only.
--     signal:ConnectionCount() is how many connections are still connected.
--   newScope(): a cleanup bag, like Trove or Janitor.
--     scope:Add(item) stores item and returns it. On Clean, a function is
--     called, something with Disconnect is disconnected, something with
--     Destroy is destroyed, something with Clean is cleaned.
--     scope:Connect(signal, fn) connects and adds the connection.
--     scope:Track(map, key, value) sets map[key] = value now and clears
--     map[key] on Clean.
--     scope:Clean() cleans the newest item first, then the next newest, and
--     leaves the scope empty. A second Clean does nothing.
--     scope:Count() is how many items it holds.
--   newPlayerScopes(): one scope per player.
--     scopes:For(player) creates the player's scope or returns it.
--     scopes:Release(player) cleans that scope and forgets it (safe twice).
--     scopes:Count() is how many player scopes exist.
-- Do not edit lifetimes-and-leaks.luau.

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Connection,
	Once: (self: Signal, fn: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	ConnectionCount: (self: Signal) -> number,
}

export type Scope = {
	Add: (self: Scope, item: any) -> any,
	Connect: (self: Scope, signal: Signal, fn: (...any) -> ()) -> Connection,
	Track: (self: Scope, map: { [any]: any }, key: any, value: any) -> (),
	Clean: (self: Scope) -> (),
	Count: (self: Scope) -> number,
}

export type PlayerScopes = {
	For: (self: PlayerScopes, player: any) -> Scope,
	Release: (self: PlayerScopes, player: any) -> (),
	Count: (self: PlayerScopes) -> number,
}

local M = {}

local function deadConnection(): Connection
	local conn = {} :: any
	conn.Connected = true
	function conn.Disconnect(_self: Connection) end
	return conn
end

function M.newSignal(): Signal
	local signal = {} :: any
	function signal.Connect(_self: Signal, _fn: (...any) -> ()): Connection
		return deadConnection()
	end
	function signal.Once(_self: Signal, _fn: (...any) -> ()): Connection
		return deadConnection()
	end
	function signal.Fire(_self: Signal, ...: any) end
	function signal.ConnectionCount(_self: Signal): number
		return -1
	end
	return signal
end

function M.newScope(): Scope
	local scope = {} :: any
	function scope.Add(_self: Scope, item: any): any
		return item
	end
	function scope.Connect(_self: Scope, signal: Signal, fn: (...any) -> ()): Connection
		return signal:Connect(fn)
	end
	function scope.Track(_self: Scope, map: { [any]: any }, key: any, value: any)
		map[key] = value
	end
	function scope.Clean(_self: Scope) end
	function scope.Count(_self: Scope): number
		return -1
	end
	return scope
end

function M.newPlayerScopes(): PlayerScopes
	local registry = {} :: any
	function registry.For(_self: PlayerScopes, _player: any): Scope
		return M.newScope()
	end
	function registry.Release(_self: PlayerScopes, _player: any) end
	function registry.Count(_self: PlayerScopes): number
		return -1
	end
	return registry
end

return M
