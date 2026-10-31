--!strict

-- Every number that belongs to a Roblox account lives in this file: your
-- experience, and in later milestones your developer product, animation,
-- meshes and textures. The repo ships every id as 0. A feature whose id
-- is 0 switches itself off and prints one warning that starts with [Ids].
--
-- To use your own ids, copy Ids.local.example.luau to Ids.local.luau in
-- this folder and fill it in. Git ignores Ids.local.luau, so your numbers
-- never land in a commit. The first script that requires Ids merges that
-- file over the defaults below.

local Ids = {
	-- Your experience (universe) id and its start place id, from the
	-- Creator Hub page for the place. Nothing in the game reads them yet.
	-- They live here so every account number sits in one file.
	UNIVERSE_ID = 0,
	PLACE_ID = 0,
}

-- Ids.local.luau returns a table with the same keys. A key this file
-- does not have, or a value that is not a whole number, is skipped with
-- a warning instead of breaking the server.
local function applyLocalOverrides()
	local folder = script.Parent
	local overrides = if folder then folder:FindFirstChild("Ids.local") else nil
	if overrides == nil then
		return
	end
	if not overrides:IsA("ModuleScript") then
		warn("[Ids] Ids.local is not a ModuleScript, so it was ignored.")
		return
	end
	local ok, loaded = pcall(require, overrides)
	if not ok or typeof(loaded) ~= "table" then
		warn("[Ids] Ids.local.luau did not return a table (" .. tostring(loaded) .. "). Using the defaults.")
		return
	end
	local values = (Ids :: unknown) :: { [string]: number }
	for key, value in loaded :: { [unknown]: unknown } do
		if typeof(key) ~= "string" or values[key] == nil then
			warn("[Ids] Ids.local.luau sets " .. tostring(key) .. ", which Ids.luau does not list. Check the spelling.")
		elseif typeof(value) ~= "number" or value < 0 or value % 1 ~= 0 then
			warn("[Ids] " .. key .. " in Ids.local.luau must be a whole number of 0 or more, so it was skipped.")
		else
			values[key] = value
		end
	end
end

applyLocalOverrides()

return Ids
