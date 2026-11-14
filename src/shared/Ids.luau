--!strict

-- Every number that belongs to a Roblox account lives in this file: your
-- experience, your developer product, your animation, and your uploaded
-- meshes and textures. The repo ships every id as 0. A feature whose id
-- is 0 switches itself off and prints one warning that starts with [Ids].
--
-- To use your own ids, copy Ids.local.example.luau to Ids.local.luau in
-- this folder and fill it in. Git ignores Ids.local.luau, so your numbers
-- never land in a commit. The first script that requires Ids merges that
-- file over the defaults below. scripts/gen-assets.mjs reads both files
-- too, to build the mesh models and material variants.

local Ids = {
	-- Your experience (universe) id. Nothing in the game reads it yet. It
	-- lives here so every account number sits in one file.
	UNIVERSE_ID = 0,

	-- The two places of the experience (from m11). PLACE_ID is the start
	-- place and becomes the Lobby; YARD_PLACE_ID is the second place, where
	-- a match runs. Both run the same code and PlaceRole picks the half
	-- from game.PlaceId. With either at 0 the game is one place, with no
	-- queue and no teleports, and the queue prompt says so.
	PLACE_ID = 0,
	YARD_PLACE_ID = 0,

	-- The Coin Pack developer product (Creator Hub > Monetization >
	-- Developer Products). It grants Config.COIN_PACK_COINS. At 0 the shop
	-- button says so and the server refuses the purchase prompt.
	COIN_PACK_PRODUCT_ID = 0,

	-- The Speed Pass game pass (Creator Hub > Monetization > Passes). Owning
	-- it adds Config.PASS_SPEED_BONUS to walk speed for good. At 0 the shop
	-- button says so and the server refuses the prompt.
	SPEED_PASS_ID = 0,

	-- Badges (Creator Hub > Engagement > Badges). FIRST_DRILL is awarded
	-- for surviving a drill, DRONE_DOWN for the wrench swing that destroys
	-- the drone. A badge at 0 is never awarded.
	BADGE_FIRST_DRILL = 0,
	BADGE_DRONE_DOWN = 0,

	-- The wrench swing Animation asset, re-authored in the Animation Editor
	-- with a KeyframeMarker named Impact on the contact frame. It must be
	-- owned by you, or by the group that owns the experience. At 0 the
	-- swing plays no animation and the spark fires on a short timer.
	WRENCH_SWING_ANIMATION = 0,

	-- Uploaded meshes. scripts/gen-assets.mjs fills assets/templates with
	-- these and writes the models Rojo maps to ReplicatedStorage.Assets. A
	-- model with any mesh id at 0 is not written, and the game uses a
	-- plain stand-in part instead.
	COIN_MESH_ID = 0,
	BEACON_MESH_ID = 0,
	BEACON_EMITTER_MESH_ID = 0,
	DRONE_BODY_MESH_ID = 0,
	DRONE_EYE_MESH_ID = 0,
	DRONE_ROTOR_FL_MESH_ID = 0,
	DRONE_ROTOR_FR_MESH_ID = 0,
	DRONE_ROTOR_BL_MESH_ID = 0,
	DRONE_ROTOR_BR_MESH_ID = 0,
	WRENCH_HANDLE_MESH_ID = 0,
	WRENCH_JAW_MESH_ID = 0,

	-- Uploaded texture maps (Image assets). Each set becomes a
	-- MaterialVariant through scripts/gen-assets.mjs, and the PLATE and
	-- COIN_GOLD sets also paint the meshes. A set whose colour map is 0 is
	-- skipped, and those surfaces keep their plain Roblox material.
	CONCRETE_COLOR_MAP_ID = 0,
	CONCRETE_METALNESS_MAP_ID = 0,
	CONCRETE_NORMAL_MAP_ID = 0,
	CONCRETE_ROUGHNESS_MAP_ID = 0,
	STEEL_COLOR_MAP_ID = 0,
	STEEL_METALNESS_MAP_ID = 0,
	STEEL_NORMAL_MAP_ID = 0,
	STEEL_ROUGHNESS_MAP_ID = 0,
	ASPHALT_COLOR_MAP_ID = 0,
	ASPHALT_METALNESS_MAP_ID = 0,
	ASPHALT_NORMAL_MAP_ID = 0,
	ASPHALT_ROUGHNESS_MAP_ID = 0,
	PLATE_COLOR_MAP_ID = 0,
	PLATE_METALNESS_MAP_ID = 0,
	PLATE_NORMAL_MAP_ID = 0,
	PLATE_ROUGHNESS_MAP_ID = 0,
	COIN_GOLD_COLOR_MAP_ID = 0,
	COIN_GOLD_METALNESS_MAP_ID = 0,
	COIN_GOLD_NORMAL_MAP_ID = 0,
	COIN_GOLD_ROUGHNESS_MAP_ID = 0,
	-- The seamless steel plate on the walkway. It has a colour map only.
	STEEL_PLATE_COLOR_MAP_ID = 0,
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

-- Turns an id into the content string that properties such as
-- Animation.AnimationId take. Returns nil for 0, so the caller can switch
-- its feature off instead of loading a broken asset.
function Ids.asset(id: number): string?
	if id <= 0 then
		return nil
	end
	return string.format("rbxassetid://%d", id)
end

return Ids
