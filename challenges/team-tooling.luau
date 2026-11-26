--!strict

-- Starts from m14-ship.
-- Level 3 check for the team-tooling lesson: shared zone validator, safe
-- ChangeHistoryService recording wrapper, hash-based asset upload planner
-- and deterministic manifest code generator.
-- Pure Luau: reads challenges/work/team_tooling.luau only.

type ZoneDef = {
	id: string,
	displayName: string,
	spawnCap: number,
	coinMultiplier: number,
	sizeX: number,
	sizeZ: number,
}

type ValidationResult = {
	ok: boolean,
	errors: { string },
}

type ChangeHistoryLike = {
	TryBeginRecording: (self: ChangeHistoryLike, name: string) -> string?,
	FinishRecording: (self: ChangeHistoryLike, id: string, operation: string) -> (),
}

type LocalAsset = {
	key: string,
	hash: string,
	bytes: number,
	assetType: "Image" | "Audio" | "Model",
}

type ManifestEntry = {
	hash: string,
	assetId: number,
}

type UploadPlan = {
	upload: { string },
	skip: { string },
	errors: { string },
}

type ToolingApi = {
	MAX_UPLOAD_BYTES: number,
	validateZones: (zones: { ZoneDef }) -> ValidationResult,
	withRecording: (chs: ChangeHistoryLike, name: string, fn: () -> ()) -> (boolean, string?),
	planUploads: (files: { LocalAsset }, manifest: { [string]: ManifestEntry }) -> UploadPlan,
	renderManifestLuau: (manifest: { [string]: ManifestEntry }) -> string,
}

local Tooling = require(script.Parent:WaitForChild("work"):WaitForChild("team_tooling")) :: ToolingApi

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function makeFakeChs(busy: boolean): (ChangeHistoryLike, { string })
	local log: { string } = {}
	local chs = {} :: ChangeHistoryLike
	function chs:TryBeginRecording(name: string): string?
		if busy then
			return nil
		end
		table.insert(log, "begin:" .. name)
		return "rec-1"
	end
	function chs:FinishRecording(id: string, operation: string)
		table.insert(log, "finish:" .. id .. ":" .. operation)
	end
	return chs, log
end

local function run(ctx: ChallengeCtx?)
	-- 1. Shared zone validator: passes valid zones, catches bad id, duplicate id, bounds.
	local validZones: { ZoneDef } = {
		{ id = "north-dock", displayName = "North Dock", spawnCap = 6, coinMultiplier = 1.0, sizeX = 80, sizeZ = 60 },
		{ id = "scrap-pit", displayName = "Scrap Pit", spawnCap = 12, coinMultiplier = 1.5, sizeX = 100, sizeZ = 100 },
	}
	local vOk = Tooling.validateZones(validZones)
	expect(ctx, "zones_valid", vOk.ok and #vOk.errors == 0, "valid zones should pass with 0 errors")

	local badZones: { ZoneDef } = {
		{ id = "North Dock", displayName = "Bad Id", spawnCap = 6, coinMultiplier = 1.0, sizeX = 50, sizeZ = 50 },
		{ id = "scrap-pit", displayName = "", spawnCap = 0, coinMultiplier = 8.0, sizeX = -10, sizeZ = 20 },
		{ id = "scrap-pit", displayName = "Duplicate", spawnCap = 5.5, coinMultiplier = 1.0, sizeX = 40, sizeZ = 40 },
	}
	local vBad = Tooling.validateZones(badZones)
	expect(
		ctx,
		"zones_invalid",
		not vBad.ok and #vBad.errors >= 6,
		"expected at least 6 errors (bad id, empty name, spawnCap 0, multiplier 8, sizeX -10, duplicate id, fractional spawnCap); got "
			.. tostring(#vBad.errors)
	)

	-- 2. ChangeHistoryService recording wrapper: commit, cancel on error, busy guard.
	local chsOk, logOk = makeFakeChs(false)
	local okCommit, errCommit = Tooling.withRecording(chsOk, "EditZone", function() end)
	expect(
		ctx,
		"recording_commit",
		okCommit and errCommit == nil and logOk[1] == "begin:EditZone" and logOk[2] == "finish:rec-1:Commit",
		"successful edit must Commit the recording"
	)

	local chsFail, logFail = makeFakeChs(false)
	local callOk, okFail, errFail = pcall(function()
		return Tooling.withRecording(chsFail, "BadEdit", function()
			error("boom")
		end)
	end)
	expect(
		ctx,
		"recording_cancel",
		callOk
			and not okFail
			and errFail ~= nil
			and string.find(tostring(errFail), "boom", 1, true) ~= nil
			and logFail[2] == "finish:rec-1:Cancel",
		"a thrown error must be caught with pcall and Cancel the recording so Studio undo does not stay locked"
	)

	local chsBusy, _ = makeFakeChs(true)
	local okBusy, errBusy = Tooling.withRecording(chsBusy, "EditZone", function() end)
	expect(
		ctx,
		"recording_busy",
		not okBusy and errBusy == "recording_busy",
		"nil from TryBeginRecording must return false, 'recording_busy'"
	)

	-- 3. Asset upload planner: skip unchanged hash, upload new/changed, reject > 20 MB.
	local manifest: { [string]: ManifestEntry } = {
		BEACON_HUM = { hash = "aaa", assetId = 1001 },
		DRONE_ALBEDO = { hash = "bbb", assetId = 1002 },
	}
	local files: { LocalAsset } = {
		{ key = "WRENCH_CLANG", hash = "ccc", bytes = 45000, assetType = "Audio" },
		{ key = "BEACON_HUM", hash = "aaa", bytes = 32000, assetType = "Audio" },
		{ key = "DRONE_ALBEDO", hash = "bbb2", bytes = 120000, assetType = "Image" },
		{ key = "HUGE_MESH", hash = "ddd", bytes = Tooling.MAX_UPLOAD_BYTES + 1, assetType = "Model" },
	}
	local plan = Tooling.planUploads(files, manifest)
	expect(
		ctx,
		"plan_upload",
		#plan.upload == 2 and plan.upload[1] == "DRONE_ALBEDO" and plan.upload[2] == "WRENCH_CLANG",
		"expected sorted upload list: DRONE_ALBEDO, WRENCH_CLANG"
	)
	expect(
		ctx,
		"plan_skip",
		#plan.skip == 1 and plan.skip[1] == "BEACON_HUM",
		"unchanged hash BEACON_HUM should be skipped"
	)
	expect(
		ctx,
		"plan_oversize",
		#plan.errors == 1 and plan.errors[1] == "HUGE_MESH",
		"file over 20 MB must be listed in errors, not uploaded"
	)

	-- 4. Deterministic Luau manifest generator.
	local rendered = Tooling.renderManifestLuau({
		WRENCH_CLANG = { hash = "ccc", assetId = 2002 },
		BEACON_HUM = { hash = "aaa", assetId = 1001 },
	})
	local posA = string.find(rendered, "BEACON_HUM = 1001", 1, true)
	local posB = string.find(rendered, "WRENCH_CLANG = 2002", 1, true)
	expect(
		ctx,
		"manifest_header",
		string.find(rendered, "--!strict", 1, true) == 1
			and string.find(rendered, "DO NOT EDIT", 1, true) ~= nil
			and string.find(rendered, "table.freeze", 1, true) ~= nil,
		"generated manifest must start with --!strict, include DO NOT EDIT, and use table.freeze"
	)
	expect(
		ctx,
		"manifest_sorted",
		posA ~= nil and posB ~= nil and posA < posB,
		"manifest entries must be sorted alphabetically so git diffs stay clean"
	)

	print("TEST SUITE DONE")
end

return {
	name = "team-tooling",
	milestone = "m14-ship",
	run = run,
}
