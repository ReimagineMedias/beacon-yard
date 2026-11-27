--!strict

-- A scope ties data to a lifetime. In a game the key is usually a Player.
-- When the player joins you call join and get a Bag for them. Anything
-- you add to that Bag, and any entry you write into a tracked table, lives
-- exactly as long as the key does.
--
-- When the player leaves, leave cleans the Bag first. Then it removes the
-- key from every tracked table and drops the Bag. Nothing stays behind,
-- which is what leaks() lets you check: it counts the entries in each
-- tracked table, and the live bags, so a test can assert that all are 0.
-- Leaving a key that never joined is safe and does nothing.

local Bag = require(script.Parent.Bag)

type Bag = Bag.Bag

export type Scope<K> = {
	track: <V>(self: Scope<K>, name: string, map: { [K]: V }) -> { [K]: V },
	join: (self: Scope<K>, key: K) -> Bag,
	bag: (self: Scope<K>, key: K) -> Bag?,
	leave: (self: Scope<K>, key: K) -> (),
	leaks: (self: Scope<K>) -> { [string]: number },
}

local Scope = {}

local function countEntries(map: { [unknown]: unknown }): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

function Scope.new<K>(): Scope<K>
	local tracked: { { name: string, map: { [K]: unknown } } } = {}
	local bags: { [K]: Bag } = {}

	local self: Scope<K> = {
		track = function<V>(_, name: string, map: { [K]: V }): { [K]: V }
			table.insert(tracked, { name = name, map = (map :: unknown) :: { [K]: unknown } })
			return map
		end,
		join = function(_, key: K): Bag
			local existing = bags[key]
			if existing then
				return existing
			end
			local created = Bag.new()
			bags[key] = created
			return created
		end,
		bag = function(_, key: K): Bag?
			return bags[key]
		end,
		leave = function(_, key: K)
			local existing = bags[key]
			if existing then
				existing:clean()
			end
			for _, entry in tracked do
				entry.map[key] = nil
			end
			bags[key] = nil
		end,
		leaks = function(_): { [string]: number }
			local counts: { [string]: number } = {}
			for _, entry in tracked do
				counts[entry.name] = countEntries((entry.map :: unknown) :: { [unknown]: unknown })
			end
			counts.bags = countEntries((bags :: unknown) :: { [unknown]: unknown })
			return counts
		end,
	}
	return self
end

return Scope
