--!strict

local ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

local function step(hash: number, unit: number): number
	local x = bit32.bxor(hash, unit)
	-- Split the FNV prime into 2^24 + 403 so Luau's doubles multiply exactly.
	return (x * 403 + bit32.lshift(x, 24)) % 0x100000000
end

local function hashSeed(text: string): number
	local hash = 0x811C9DC5
	for _, point in utf8.codes(text) do
		if point > 0xFFFF then
			-- JavaScript's charCodeAt hashes UTF-16 code units.
			point -= 0x10000
			hash = step(hash, 0xD800 + bit32.rshift(point, 10))
			hash = step(hash, 0xDC00 + bit32.band(point, 0x3FF))
		else
			hash = step(hash, point)
		end
	end
	return hash
end

local function crockford(hash: number): string
	local out = ""
	for i = 3, 0, -1 do
		local digit = bit32.band(bit32.rshift(hash, i * 5), 31) + 1
		out ..= string.sub(ALPHABET, digit, digit)
	end
	return out
end

return function(challengeId: string): string
	local h1 = hashSeed("beacon-yard:pass:" .. challengeId)
	local h2 = hashSeed(tostring(h1) .. ":" .. challengeId)
	return "BY-" .. crockford(h1) .. "-" .. crockford(h2)
end
