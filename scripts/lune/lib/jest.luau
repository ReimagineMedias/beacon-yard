--!nocheck
-- The slice of Jest-Lua's API the specs in unit/specs use: describe, it,
-- beforeEach, and expect with toBe, toEqual, toBeNil, toBeCloseTo,
-- toBeGreaterThan(OrEqual), toBeLessThan(OrEqual), toContain,
-- toHaveLength, toThrow, toBeTruthy, toBeFalsy, toMatch and `.never`.
-- A spec that runs here runs the same way under Jest-Lua in Roblox; the
-- reverse is not promised, so keep specs to these matchers.

local Jest = {}

local results = { passed = 0, failed = 0, failures = {} }
local stack = {}
local hooks = { { beforeEach = {} } }

local function show(value): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	if type(value) == "table" then
		local parts = {}
		local count = 0
		for key, item in value do
			count += 1
			if count > 8 then
				table.insert(parts, "...")
				break
			end
			table.insert(parts, tostring(key) .. "=" .. show(item))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(value)
end

local function deepEqual(a, b): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function matchers(actual, negate: boolean)
	local self = {}
	local function check(ok: boolean, message: string)
		if negate then
			ok = not ok
			message = "not " .. message
		end
		if not ok then
			error("expected " .. show(actual) .. " " .. message, 3)
		end
	end
	function self.toBe(expected)
		check(actual == expected, "to be " .. show(expected))
	end
	function self.toEqual(expected)
		check(deepEqual(actual, expected), "to equal " .. show(expected))
	end
	self.toStrictEqual = self.toEqual
	function self.toBeNil()
		check(actual == nil, "to be nil")
	end
	function self.toBeTruthy()
		check(actual ~= nil and actual ~= false, "to be truthy")
	end
	function self.toBeFalsy()
		check(actual == nil or actual == false, "to be falsy")
	end
	function self.toBeCloseTo(expected: number, digits: number?)
		local tolerance = 10 ^ -(digits or 2) / 2
		check(type(actual) == "number" and math.abs(actual - expected) < tolerance, "to be close to " .. show(expected))
	end
	function self.toBeGreaterThan(expected: number)
		check(type(actual) == "number" and actual > expected, "to be greater than " .. show(expected))
	end
	function self.toBeGreaterThanOrEqual(expected: number)
		check(type(actual) == "number" and actual >= expected, "to be >= " .. show(expected))
	end
	function self.toBeLessThan(expected: number)
		check(type(actual) == "number" and actual < expected, "to be less than " .. show(expected))
	end
	function self.toBeLessThanOrEqual(expected: number)
		check(type(actual) == "number" and actual <= expected, "to be <= " .. show(expected))
	end
	function self.toContain(expected)
		local found = false
		if type(actual) == "string" then
			found = string.find(actual, expected, 1, true) ~= nil
		elseif type(actual) == "table" then
			found = table.find(actual, expected) ~= nil
		end
		check(found, "to contain " .. show(expected))
	end
	function self.toHaveLength(expected: number)
		local length = if type(actual) == "string" or type(actual) == "table" then #actual else -1
		check(length == expected, "to have length " .. show(expected))
	end
	function self.toMatch(pattern: string)
		check(type(actual) == "string" and string.find(actual, pattern) ~= nil, "to match " .. show(pattern))
	end
	function self.toThrow(expected: string?)
		local ok, err = pcall(actual)
		local message = tostring(err)
		local threw = not ok and (expected == nil or string.find(message, expected, 1, true) ~= nil)
		check(threw, "to throw" .. if expected then " " .. show(expected) else "")
	end
	return self
end

function Jest.expect(actual)
	local self = matchers(actual, false)
	self.never = matchers(actual, true)
	return self
end

function Jest.describe(name: string, body: () -> ())
	table.insert(stack, name)
	table.insert(hooks, { beforeEach = {} })
	body()
	table.remove(hooks)
	table.remove(stack)
end

function Jest.beforeEach(fn: () -> ())
	table.insert(hooks[#hooks].beforeEach, fn)
end

function Jest.it(name: string, body: () -> ())
	local full = table.concat(stack, " > ") .. " > " .. name
	local ok, err = pcall(function()
		for _, level in hooks do
			for _, hook in level.beforeEach do
				hook()
			end
		end
		body()
	end)
	if ok then
		results.passed += 1
	else
		results.failed += 1
		table.insert(results.failures, full .. "\n      " .. tostring(err))
	end
end
Jest.test = Jest.it

function Jest.results()
	return results
end

return Jest
