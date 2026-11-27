--!strict

-- A bag collects things that must be cleaned up later, such as event
-- connections, spawned threads, Instances and functions. Trove, Maid and
-- Janitor do the same job. You add each thing as you create it, and one
-- call to clean releases them all.
--
-- Cleaning runs in reverse order, last in and first out, so a thing that
-- depends on an earlier one is released before it. Calling clean twice is
-- safe. Things added while the bag is cleaning are cleaned too. A child
-- bag is cleaned when its parent is. Adding something the bag does not
-- know how to clean is an error at add time, not later.

export type Bag = {
	add: <T>(self: Bag, item: T) -> T,
	connect: <S, C, A...>(self: Bag, signal: { Connect: (S, (A...) -> ()) -> C }, fn: (A...) -> ()) -> C,
	child: (self: Bag) -> Bag,
	clean: (self: Bag) -> (),
	count: (self: Bag) -> number,
	destroy: (self: Bag) -> (),
}

local Bag = {}

-- Turns an item into the function that cleans it, or errors if it cannot.
local function cleanupFor(item: unknown): () -> ()
	local kind = typeof(item)
	if kind == "function" then
		local fn = item :: () -> ()
		return fn
	elseif kind == "thread" then
		local thread = item :: thread
		return function()
			pcall(task.cancel, thread)
		end
	elseif kind == "RBXScriptConnection" then
		local connection = item :: RBXScriptConnection
		return function()
			connection:Disconnect()
		end
	elseif kind == "Instance" then
		local instance = item :: Instance
		return function()
			instance:Destroy()
		end
	elseif kind == "table" then
		local methods = item :: { [string]: unknown }
		local disconnect = methods.Disconnect
		if typeof(disconnect) == "function" then
			local call = disconnect :: (unknown) -> ()
			return function()
				call(item)
			end
		end
		local destroy = methods.Destroy
		if typeof(destroy) == "function" then
			local call = destroy :: (unknown) -> ()
			return function()
				call(item)
			end
		end
	end
	error(
		"Bag.add: cannot clean a "
			.. kind
			.. ". Pass a function, thread, connection, Instance, or a table with a Disconnect or Destroy method.",
		3
	)
end

function Bag.new(): Bag
	local cleanups: { () -> () } = {}

	local self: Bag
	self = {
		add = function<T>(_, item: T): T
			table.insert(cleanups, cleanupFor(item))
			return item
		end,
		connect = function<S, C, A...>(_, signal: { Connect: (S, (A...) -> ()) -> C }, fn: (A...) -> ()): C
			local connection = signal.Connect((signal :: unknown) :: S, fn)
			table.insert(cleanups, cleanupFor(connection))
			return connection
		end,
		child = function(_)
			local child = Bag.new()
			table.insert(cleanups, function()
				child:clean()
			end)
			return child
		end,
		clean = function(_)
			-- Pop until empty, so items added by a cleanup are cleaned as well.
			while #cleanups > 0 do
				local cleanup = table.remove(cleanups) :: () -> ()
				cleanup()
			end
		end,
		count = function(_)
			return #cleanups
		end,
		destroy = function(_)
			self:clean()
		end,
	}
	return self
end

return Bag
