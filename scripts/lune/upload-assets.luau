--!nocheck
-- Uploads the yard's texture maps to Roblox with Open Cloud and writes the
-- asset ids to a manifest, so nobody uploads 15 images by hand and copies
-- 15 numbers. Each file in assets/textures/<set>/ maps to one key in
-- Ids.luau: assets/textures/concrete/..._NormalGL.jpg is
-- CONCRETE_NORMAL_MAP_ID. Files are uploaded as Image assets, because
-- texture properties need an image id (a Decal upload makes a second
-- asset whose id they would need instead).
--
-- The manifest, assets/upload-manifest.json, is git-ignored: it holds your
-- account's ids, and the repo's id guard forbids committing them. Each
-- entry keeps the asset id and the SHA-256 of the file it came from. A
-- key whose file is unchanged is skipped, so a second run uploads only
-- what is new or edited; an edited file is uploaded as a new asset. A file
-- over MAX_BYTES (20 MB) stops the run before anything is sent. At the end the script prints the lines to paste into
-- src/shared/Ids.local.luau; then run node scripts/gen-assets.mjs.
--
-- Usage (from the repo root):
--   lune run scripts/lune/upload-assets -- --creator user:<id>|group:<id> [--dry-run]
-- The API key comes from ROBLOX_API_KEY (Assets API, Read and Write) and is
-- never printed. Without it, or with --dry-run, nothing is sent.

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local API = "https://apis.roblox.com/assets/v1"
local TEXTURES = "assets/textures"
local MANIFEST = "assets/upload-manifest.json"
local MAX_BYTES = 20 * 1024 * 1024
local SUFFIXES = {
	Color = "COLOR",
	NormalGL = "NORMAL",
	Roughness = "ROUGHNESS",
	Metalness = "METALNESS",
}

local function fail(message: string)
	print("upload-assets: " .. message)
	process.exit(1)
end

-- Every texture file with the Ids key it fills, sorted by key.
local function plan(): { { key: string, file: string } }
	local entries = {}
	for _, set in fs.readDir(TEXTURES) do
		local dir = TEXTURES .. "/" .. set
		if fs.isDir(dir) then
			for _, file in fs.readDir(dir) do
				local suffix = string.match(file, "_([%a]+)%.jpg$") or string.match(file, "_([%a]+)%.png$")
				local map = suffix and SUFFIXES[suffix]
				if map then
					table.insert(entries, {
						key = string.upper(set) .. "_" .. map .. "_MAP_ID",
						file = dir .. "/" .. file,
					})
				end
			end
		end
	end
	table.sort(entries, function(a, b)
		return a.key < b.key
	end)
	return entries
end

-- key -> { id, sha256 }. An entry written before hashes existed (a bare
-- id) is read with an empty hash and adopts the file's hash on this run.
local function readManifest(): { [string]: { id: string, sha256: string } }
	if not fs.isFile(MANIFEST) then
		return {}
	end
	local ok, decoded = pcall(serde.decode, "json", fs.readFile(MANIFEST))
	if not ok or type(decoded) ~= "table" then
		fail(MANIFEST .. " is not valid JSON; fix or delete it")
	end
	local manifest = {}
	for key, value in decoded do
		if type(value) == "string" then
			manifest[key] = { id = value, sha256 = "" }
		elseif type(value) == "table" and type(value.id) == "string" then
			manifest[key] = { id = value.id, sha256 = if type(value.sha256) == "string" then value.sha256 else "" }
		end
	end
	return manifest
end

local function multipart(request: string, fileName: string, contentType: string, bytes: string): (string, string)
	local boundary = "BeaconYard" .. tostring(math.random(1e8, 9e8))
	local body = table.concat({
		"--" .. boundary,
		'Content-Disposition: form-data; name="request"',
		"",
		request,
		"--" .. boundary,
		string.format('Content-Disposition: form-data; name="fileContent"; filename="%s"', fileName),
		"Content-Type: " .. contentType,
		"",
		bytes,
		"--" .. boundary .. "--",
		"",
	}, "\r\n")
	return body, boundary
end

local function upload(key: string, file: string, creator: { [string]: string }, apiKey: string): string
	local fileName = string.match(file, "([^/]+)$")
	local request = serde.encode("json", {
		assetType = "Image",
		displayName = "Beacon Yard " .. key,
		description = "Texture map for Beacon Yard (" .. fileName .. ")",
		creationContext = { creator = creator },
	})
	local contentType = if string.match(file, "%.png$") then "image/png" else "image/jpeg"
	local body, boundary = multipart(request, fileName, contentType, fs.readFile(file))
	local response = net.request({
		url = API .. "/assets",
		method = "POST",
		headers = { ["x-api-key"] = apiKey, ["content-type"] = "multipart/form-data; boundary=" .. boundary },
		body = body,
	})
	if not response.ok then
		fail(key .. ": upload gave " .. tostring(response.statusCode) .. " " .. response.body)
	end
	local operation = serde.decode("json", response.body).path
	for _ = 1, 60 do
		task.wait(2)
		local poll = net.request({ url = API .. "/" .. operation, headers = { ["x-api-key"] = apiKey } })
		local status = serde.decode("json", poll.body)
		if status.done then
			if status.error then
				fail(key .. ": " .. serde.encode("json", status.error))
			end
			return tostring(status.response.assetId)
		end
	end
	fail(key .. ": the upload did not finish in two minutes")
	return ""
end

local args = process.args
local dryRun = table.find(args, "--dry-run") ~= nil
local creatorArg = nil
for index, arg in args do
	if arg == "--creator" then
		creatorArg = args[index + 1]
	end
end

local manifest = readManifest()
local todo = {}
local adopted = false
for _, entry in plan() do
	local bytes = fs.readFile(entry.file)
	if #bytes > MAX_BYTES then
		fail(string.format("%s is %.1f MB, over the 20 MB cap", entry.file, #bytes / 1048576))
	end
	entry.sha256 = serde.hash("sha256", bytes)
	local known = manifest[entry.key]
	if known == nil then
		table.insert(todo, entry)
	elseif known.sha256 == "" then
		known.sha256 = entry.sha256
		adopted = true
	elseif known.sha256 ~= entry.sha256 then
		entry.changed = true
		table.insert(todo, entry)
	end
end
if adopted and not dryRun then
	fs.writeFile(MANIFEST, serde.encode("json", manifest, true))
end
print(string.format("upload-assets: %d texture maps, %d unchanged in %s", #plan(), #plan() - #todo, MANIFEST))
for _, entry in todo do
	print(
		string.format(
			"  would upload %s as %s%s",
			entry.file,
			entry.key,
			if entry.changed then " (file changed)" else ""
		)
	)
end

local apiKey = process.env.ROBLOX_API_KEY
if dryRun or #todo == 0 then
	return
end
if apiKey == nil or apiKey == "" then
	fail("set ROBLOX_API_KEY, or pass --dry-run")
end
local kind, id = string.match(creatorArg or "", "^(%a+):(%d+)$")
if kind ~= "user" and kind ~= "group" then
	fail("pass --creator user:<id> or --creator group:<id>")
end
local creator = if kind == "user" then { userId = id } else { groupId = id }

for _, entry in todo do
	manifest[entry.key] = { id = upload(entry.key, entry.file, creator, apiKey), sha256 = entry.sha256 }
	-- Saved after every upload, so a failure later loses nothing.
	fs.writeFile(MANIFEST, serde.encode("json", manifest, true))
	print("  uploaded " .. entry.key)
end

print("Paste into src/shared/Ids.local.luau, then run node scripts/gen-assets.mjs:")
local keys = {}
for key in manifest do
	table.insert(keys, key)
end
table.sort(keys)
for _, key in keys do
	print(string.format("\t%s = %s,", key, manifest[key].id))
end
