# Ecosystem tools, level 3: the version rule package managers share

Starts from `m06-drone-wrench`.

The check is `challenges/ecosystem-tools.luau`. It is not part of the default suite. You edit `challenges/work/version_req.luau`. It needs no package manager and no network: it checks the rule that Wally's manifest and Cargo share, where a bare `1.2.3` means `^1.2.3`.

```lua
require(game.ReplicatedStorage.GameTests.challenges["ecosystem-tools"]).run(nil)
```

- `req_caret_major`, `req_caret_is_default`: `^1.2.3` allows `>=1.2.3, <2.0.0`, and the bare form is the same rule.
- `req_zero_minor`, `req_zero_patch`: below 1.0.0 the left-most non-zero number is the one that may not change. `0.7.5` allows `0.7.9` and not `0.8.0`. `0.0.3` allows only `0.0.3`.
- `req_tilde`: `~1.2.3` allows `>=1.2.3, <1.3.0`.
- `req_exact`: `=1.2.3` allows only `1.2.3`.
- `req_numeric_order`: compare parts as numbers. As text, `1.10.0` sorts before `1.9.0`. Junk input returns false.

The stock file compares the two strings for equality, so every check that expects a release newer than the request fails.

## Sketch

`work/version_req.luau`

```lua
local VersionReq = {}

local function parse(text: string): { number }?
	local major, minor, patch = string.match(text, "^(%d+)%.(%d+)%.(%d+)$")
	if major == nil or minor == nil or patch == nil then
		return nil
	end
	return { tonumber(major) :: number, tonumber(minor) :: number, tonumber(patch) :: number }
end

local function compare(a: { number }, b: { number }): number
	for i = 1, 3 do
		local x, y = a[i] :: number, b[i] :: number
		if x ~= y then
			return if x < y then -1 else 1
		end
	end
	return 0
end

function VersionReq.satisfies(requirement: string, version: string): boolean
	local actual = parse(version)
	if actual == nil then
		return false
	end
	local operator = string.sub(requirement, 1, 1)
	local body = requirement
	if operator == "^" or operator == "~" or operator == "=" then
		body = string.sub(requirement, 2)
	else
		operator = "^"
	end
	local base = parse(body)
	if base == nil then
		return false
	end
	if compare(actual, base) < 0 then
		return false
	end
	if operator == "=" then
		return compare(actual, base) == 0
	end
	local upper: { number }
	if operator == "~" then
		upper = { base[1] :: number, (base[2] :: number) + 1, 0 }
	elseif base[1] ~= 0 then
		upper = { (base[1] :: number) + 1, 0, 0 }
	elseif base[2] ~= 0 then
		upper = { 0, (base[2] :: number) + 1, 0 }
	else
		upper = { 0, 0, (base[3] :: number) + 1 }
	end
	return compare(actual, upper) < 0
end

return VersionReq
```

In a `wally.toml`, `ProfileStore = "lm-loleris/profilestore@1.0.3"` asks for `^1.0.3`, so a later `wally update` may take 1.9.0 but never 2.0.0. At 0.x, one minor step is the breaking one.
