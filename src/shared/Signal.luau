--!strict

-- A signal lets one part of the game announce something and any number of
-- other parts react to it. You Connect a function, and every Fire calls it.
-- This one is small, like GoodSignal, and does not need an Instance.
--
-- Fire runs the listeners at once, in the order they connected. A listener
-- that disconnects during a Fire does not run after that. A listener that
-- connects during a Fire waits for the next one. Each listener runs with
-- task.spawn, so one that yields or errors does not stop the others.
-- FireDeferred waits for the next resume point instead. Wait pauses the
-- running thread until the next Fire and hands back the fired values.

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	FireDeferred: (self: Signal<T...>, T...) -> (),
	Wait: (self: Signal<T...>) -> T...,
	DisconnectAll: (self: Signal<T...>) -> (),
	Destroy: (self: Signal<T...>) -> (),
	ListenerCount: (self: Signal<T...>) -> number,
}

type Listener<T...> = {
	fn: (T...) -> (),
	connection: Connection,
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local listeners: { Listener<T...> } = {}

	local function connect(fn: (T...) -> ()): Connection
		local connection: Connection = {
			Connected = true,
			Disconnect = function(self: Connection)
				if not self.Connected then
					return
				end
				self.Connected = false
				for index, listener in listeners do
					if listener.connection == self then
						table.remove(listeners, index)
						break
					end
				end
			end,
		}
		table.insert(listeners, { fn = fn, connection = connection })
		return connection
	end

	local function once(fn: (T...) -> ()): Connection
		local connection: Connection
		connection = connect(function(...: T...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end

	local function disconnectAll()
		for _, listener in table.clone(listeners) do
			listener.connection:Disconnect()
		end
	end

	local self: Signal<T...> = {
		Connect = function(_, fn)
			return connect(fn)
		end,
		Once = function(_, fn)
			return once(fn)
		end,
		Fire = function(_, ...: T...)
			-- Work on a copy, so listeners added during the Fire wait for the next one.
			for _, listener in table.clone(listeners) do
				if listener.connection.Connected then
					task.spawn(listener.fn, ...)
				end
			end
		end,
		FireDeferred = function(_, ...: T...)
			-- This is how Roblox's Deferred SignalBehavior works: each listener is
			-- scheduled with task.defer and runs at the next resume point, not now.
			for _, listener in table.clone(listeners) do
				task.defer(function(...: T...)
					if listener.connection.Connected then
						listener.fn(...)
					end
				end, ...)
			end
		end,
		Wait = function(_): T...
			local thread = coroutine.running()
			once(function(...: T...)
				task.spawn(thread, ...)
			end)
			return coroutine.yield()
		end,
		DisconnectAll = function(_)
			disconnectAll()
		end,
		Destroy = function(_)
			disconnectAll()
		end,
		ListenerCount = function(_)
			return #listeners
		end,
	}
	return self
end

return Signal
