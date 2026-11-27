--!strict

-- A network budget says how many bytes per second each system may send.
-- You cannot keep a budget you do not measure, so each system records the
-- size of what it sends, and this module turns that into a rate.
-- The rate is the bytes recorded in the last windowSeconds, divided by the
-- window. Older records are dropped. Time is passed in, never read here.
-- report lines the rates up against the budgets and flags the ones over.
-- payloadBytes only estimates the size of a remote payload. Studio's
-- Network Stats window is the truth, so use this for trends and tests.

export type Row = {
	system: string,
	bytesPerSecond: number,
	budget: number?,
	over: boolean,
}

type Entry = {
	t: number,
	bytes: number,
}

export type NetBudget = {
	_window: number,
	_entries: { [string]: { Entry } },
	record: (self: NetBudget, system: string, bytes: number, now: number) -> (),
	rate: (self: NetBudget, system: string, now: number) -> number,
	total: (self: NetBudget, now: number) -> number,
	report: (self: NetBudget, now: number, budgets: { [string]: number }) -> { Row },
}

local NetBudget = {}
NetBudget.__index = NetBudget

function NetBudget.new(windowSeconds: number): NetBudget
	local self = {
		_window = windowSeconds,
		_entries = {},
	}
	local object: unknown = setmetatable(self, NetBudget)
	return object :: NetBudget
end

-- Drops the entries older than the window and returns what is left.
local function fresh(self: NetBudget, system: string, now: number): { Entry }
	local entries = self._entries[system]
	if entries == nil then
		return {}
	end
	local kept: { Entry } = {}
	for _, entry in entries do
		if entry.t >= now - self._window then
			table.insert(kept, entry)
		end
	end
	self._entries[system] = kept
	return kept
end

function NetBudget.record(self: NetBudget, system: string, bytes: number, now: number)
	local entries = fresh(self, system, now)
	table.insert(entries, { t = now, bytes = bytes })
	self._entries[system] = entries
end

function NetBudget.rate(self: NetBudget, system: string, now: number): number
	local sum = 0
	for _, entry in fresh(self, system, now) do
		sum += entry.bytes
	end
	return sum / self._window
end

function NetBudget.total(self: NetBudget, now: number): number
	local sum = 0
	for system in self._entries do
		sum += self:rate(system, now)
	end
	return sum
end

function NetBudget.report(self: NetBudget, now: number, budgets: { [string]: number }): { Row }
	local names: { [string]: boolean } = {}
	for system in self._entries do
		names[system] = true
	end
	for system in budgets do
		names[system] = true
	end
	local rows: { Row } = {}
	for system in names do
		local bytesPerSecond = self:rate(system, now)
		local budget = budgets[system]
		table.insert(rows, {
			system = system,
			bytesPerSecond = bytesPerSecond,
			budget = budget,
			over = budget ~= nil and bytesPerSecond > budget,
		})
	end
	table.sort(rows, function(a: Row, b: Row)
		if a.bytesPerSecond ~= b.bytesPerSecond then
			return a.bytesPerSecond > b.bytesPerSecond
		end
		return a.system < b.system
	end)
	return rows
end

-- An estimate of the bytes a remote payload costs, not an exact count.
-- Studio's Network Stats are the truth. A type not listed counts as 1, and
-- a table that contains itself is not handled.
function NetBudget.payloadBytes(value: unknown): number
	local kind = typeof(value)
	if kind == "buffer" then
		return buffer.len(value :: buffer)
	elseif kind == "string" then
		return #(value :: string) + 2
	elseif kind == "number" then
		return 9
	elseif kind == "boolean" then
		return 2
	elseif kind == "nil" then
		return 1
	elseif kind == "Vector3" then
		return 13
	elseif kind == "table" then
		local sum = 2
		for k, v in value :: { [unknown]: unknown } do
			sum += NetBudget.payloadBytes(k) + NetBudget.payloadBytes(v)
		end
		return sum
	end
	return 1
end

return NetBudget
