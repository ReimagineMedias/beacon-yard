--!strict

-- Exploit strikes should follow a player from server to server. This
-- module is the pure part of that: the shape of a stored record, how to
-- check one that came back from storage, and how to merge two copies.
--
-- Two servers can hold different strikes for the same player at the same
-- moment. The DataStore write uses UpdateAsync with merge, so two servers
-- never overwrite each other. Merge is a union that drops duplicates and
-- old strikes, so the order of the two records does not matter, and merging
-- the same record twice changes nothing. A duplicate is the same id: each
-- strike gets a unique id when it happens (StrikeService uses a GUID), so
-- two real strikes of one kind in the same second both count. A stored
-- strike from before ids gets legacyId (kind, second and server), the key
-- merge used then. A MessagingService message carries one strike to the
-- other servers. Anything malformed becomes empty or nil.

local ExploitWatch = require(script.Parent.ExploitWatch)

export type Strike = { id: string, kind: ExploitWatch.Kind, at: number, server: string }
export type Record = { strikes: { Strike }, bans: number }
export type Message = { u: number, i: string, k: string, t: number, s: string }

local StrikeLedger = {}

-- The newest strikes kept per player, so a record can never grow without limit.
StrikeLedger.MAX_STRIKES = 50

local KINDS: { [string]: ExploitWatch.Kind } = {
	speed = "speed",
	teleport = "teleport",
	swing_rate = "swing_rate",
	swing_origin = "swing_origin",
	honeypot = "honeypot",
}

local function isNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- The id a strike saved without one gets: what merge keyed on before ids.
function StrikeLedger.legacyId(kind: string, at: number, server: string): string
	return kind .. "|" .. tostring(at) .. "|" .. server
end

local function readStrike(raw: unknown): Strike?
	if typeof(raw) ~= "table" then
		return nil
	end
	local fields = raw :: { [unknown]: unknown }
	local kind = fields.kind
	local at = fields.at
	local server = fields.server
	if typeof(kind) ~= "string" or typeof(server) ~= "string" or not isNumber(at) then
		return nil
	end
	local known: ExploitWatch.Kind? = KINDS[kind :: string]
	if known == nil then
		return nil
	end
	local id = fields.id
	if typeof(id) ~= "string" or id == "" then
		id = StrikeLedger.legacyId(known, at :: number, server :: string)
	end
	return { id = id :: string, kind = known, at = at :: number, server = server :: string }
end

function StrikeLedger.empty(): Record
	return { strikes = {}, bans = 0 }
end

-- Checks a value read from the DataStore.
function StrikeLedger.read(raw: unknown): Record
	if typeof(raw) ~= "table" then
		return StrikeLedger.empty()
	end
	local fields = raw :: { [unknown]: unknown }
	local record = StrikeLedger.empty()
	local strikes = fields.strikes
	if typeof(strikes) == "table" then
		for _, item in strikes :: { unknown } do
			local strike = readStrike(item)
			if strike ~= nil then
				table.insert(record.strikes, strike)
			end
		end
	end
	local bans = fields.bans
	if isNumber(bans) and (bans :: number) >= 0 and (bans :: number) == math.floor(bans :: number) then
		record.bans = bans :: number
	end
	return record
end

-- Returns a new record. The old one is not changed.
function StrikeLedger.add(record: Record, strike: Strike): Record
	local strikes = table.clone(record.strikes)
	table.insert(strikes, { id = strike.id, kind = strike.kind, at = strike.at, server = strike.server })
	while #strikes > StrikeLedger.MAX_STRIKES do
		table.remove(strikes, 1)
	end
	return { strikes = strikes, bans = record.bans }
end

local function before(a: Strike, b: Strike): boolean
	if a.at ~= b.at then
		return a.at < b.at
	end
	if a.kind ~= b.kind then
		return a.kind < b.kind
	end
	if a.server ~= b.server then
		return a.server < b.server
	end
	return a.id < b.id
end

function StrikeLedger.merge(a: Record, b: Record, now: number, windowSeconds: number): Record
	local oldest = now - windowSeconds
	local seen: { [string]: boolean } = {}
	local union: { Strike } = {}
	for _, source in { a, b } do
		for _, strike in source.strikes do
			if strike.at >= oldest and not seen[strike.id] then
				seen[strike.id] = true
				table.insert(union, { id = strike.id, kind = strike.kind, at = strike.at, server = strike.server })
			end
		end
	end
	table.sort(union, before)
	while #union > StrikeLedger.MAX_STRIKES do
		table.remove(union, 1)
	end
	return { strikes = union, bans = math.max(a.bans, b.bans) }
end

function StrikeLedger.encodeMessage(userId: number, strike: Strike): Message
	return { u = userId, i = strike.id, k = strike.kind, t = strike.at, s = strike.server }
end

function StrikeLedger.decodeMessage(raw: unknown): (number?, Strike?)
	if typeof(raw) ~= "table" then
		return nil, nil
	end
	local fields = raw :: { [unknown]: unknown }
	local userId = fields.u
	local strike = readStrike({ id = fields.i, kind = fields.k, at = fields.t, server = fields.s })
	if not isNumber(userId) or strike == nil then
		return nil, nil
	end
	return userId :: number, strike
end

return StrikeLedger
