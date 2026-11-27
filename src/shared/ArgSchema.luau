--!strict

-- A remote event hands the server whatever the client felt like sending.
-- A schema says what each argument must look like, so the server can drop
-- a bad call before it touches any game state.
--
-- A schema is a list with one spec per argument. A spec is a type name, or
-- a table that adds limits such as min, max, maxLength or oneOf. Numbers
-- and Vector3 parts must be finite, because NaN breaks comparisons. Pass
-- the argument count from select("#", ...), so a missing argument and an
-- extra one are both caught. check gives a short reason for the log.

export type TypeName = "string" | "number" | "boolean" | "Vector3" | "table"

export type SpecTable = {
	type: TypeName,
	optional: boolean?,
	min: number?,
	max: number?,
	integer: boolean?,
	maxLength: number?,
	oneOf: { string }?,
	maxMagnitude: number?,
}

export type Spec = TypeName | SpecTable
export type Schema = { Spec }

local ArgSchema = {}

local DEFAULT_MAX_LENGTH = 200

local function finite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function asTable(spec: SpecTable | string): SpecTable
	if typeof(spec) == "table" then
		return spec
	end
	return { type = spec :: TypeName }
end

-- nil when the value fits the spec, else a short reason.
local function problem(spec: SpecTable, value: unknown): string?
	if typeof(value) ~= spec.type then
		return "expected " .. spec.type
	end
	if spec.type == "number" then
		local n = value :: number
		if not finite(n) then
			return "number is not finite"
		end
		if spec.integer == true and n ~= math.floor(n) then
			return "expected an integer"
		end
		if spec.min ~= nil and n < spec.min then
			return "number below " .. tostring(spec.min)
		end
		if spec.max ~= nil and n > spec.max then
			return "number above " .. tostring(spec.max)
		end
	elseif spec.type == "string" then
		local s = value :: string
		if #s > (spec.maxLength or DEFAULT_MAX_LENGTH) then
			return "string too long"
		end
		if spec.oneOf ~= nil and table.find(spec.oneOf, s) == nil then
			return "string not allowed"
		end
	elseif spec.type == "Vector3" then
		local v = value :: Vector3
		if not (finite(v.X) and finite(v.Y) and finite(v.Z)) then
			return "vector is not finite"
		end
		if spec.maxMagnitude ~= nil and v.Magnitude > spec.maxMagnitude then
			return "vector too long"
		end
	end
	return nil
end

function ArgSchema.check(schema: Schema, args: { unknown }, count: number): (boolean, string?)
	if count > #schema then
		return false, "too many arguments"
	end
	for i, raw in schema do
		local spec = asTable(raw)
		local value = args[i]
		if value == nil then
			if spec.optional ~= true then
				return false, "arg " .. i .. ": missing"
			end
		else
			local reason = problem(spec, value)
			if reason ~= nil then
				return false, "arg " .. i .. ": " .. reason
			end
		end
	end
	return true, nil
end

-- Like "(string, number?)", for logs.
function ArgSchema.describe(schema: Schema): string
	local parts = {}
	for _, raw in schema do
		local spec = asTable(raw)
		table.insert(parts, spec.type .. if spec.optional == true then "?" else "")
	end
	return "(" .. table.concat(parts, ", ") .. ")"
end

return ArgSchema
