#!/usr/bin/env node
// Publishes a built place file to Roblox with Open Cloud, so a deploy is a
// command instead of Studio's File > Publish. It calls the Assets API's
// Update Asset endpoint (a place is an asset, so its place id is its asset
// id), then polls the operation it returns until the new version is live.
//
// Usage:
//   node scripts/publish-place.mjs <lobby|yard|both|PLACE_ID> <file.rbxlx> [--ids FILE] [--dry-run]
//
//   lobby  publishes to PLACE_ID from Ids.local.luau, the start place
//   yard   publishes to YARD_PLACE_ID
//   both   does the lobby, then the yard. Both places run the same built
//          file, so the one build goes to each
//   --ids  read the ids from this file instead of src/shared/Ids.local.luau
//          (the deploy workflow writes the file from a secret)
//   --dry-run  print what would be sent and stop. No key is needed
//
// The API key comes from the ROBLOX_API_KEY environment variable and is
// never printed. It needs the Assets API with Read and Write on your
// experience. See "Deploying" in the README.
//
// Needs Node 18 or newer, for fetch, FormData and Blob.

import { existsSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { loadIds } from "./lib/ids.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const API = "https://apis.roblox.com/assets/v1";

function fail(message) {
	console.error(`publish-place: ${message}`);
	process.exit(1);
}

const args = process.argv.slice(2);
const dryRun = args.includes("--dry-run");
const idsIndex = args.indexOf("--ids");
const idsFile = idsIndex >= 0 ? args[idsIndex + 1] : undefined;
if (idsIndex >= 0 && !idsFile) {
	fail("--ids needs a file");
}
const positional = args.filter((arg, index) => !arg.startsWith("--") && args[index - 1] !== "--ids");
const [target, file] = positional;
if (!target || !file) {
	fail("usage: publish-place.mjs <lobby|yard|both|PLACE_ID> <file.rbxlx> [--ids FILE] [--dry-run]");
}

const ext = path.extname(file).toLowerCase();
const contentTypes = { ".rbxlx": "application/xml", ".rbxl": "application/octet-stream" };
if (!contentTypes[ext]) {
	fail(`${file} is not a .rbxlx or .rbxl place file`);
}
if (!existsSync(file)) {
	fail(`${file} does not exist. Build it first with rojo build`);
}

// Which place ids to publish to, in order.
function placeIds() {
	if (/^\d+$/.test(target)) {
		return [{ name: "place", id: target }];
	}
	const { ids } = loadIds(root, idsFile);
	const lobby = { name: "lobby", id: ids.PLACE_ID };
	const yard = { name: "yard", id: ids.YARD_PLACE_ID };
	const chosen = { lobby: [lobby], yard: [yard], both: [lobby, yard] }[target];
	if (!chosen) {
		fail(`unknown target '${target}'. Use lobby, yard, both or a place id`);
	}
	for (const place of chosen) {
		if (!place.id || place.id === "0") {
			fail(`the ${place.name} place id is not set in ${idsFile ?? "src/shared/Ids.local.luau"}`);
		}
	}
	return chosen;
}

const key = process.env.ROBLOX_API_KEY;
if (!dryRun && !key) {
	fail("set the ROBLOX_API_KEY environment variable");
}

async function publish(place) {
	const url = `${API}/assets/${place.id}`;
	const request = `{"assetId": ${place.id}, "assetType": "Place", "published": true}`;
	console.log(`${place.name}: PATCH ${url}`);
	console.log(`${place.name}: request ${request}, fileContent ${path.basename(file)} (${contentTypes[ext]})`);
	if (dryRun) {
		return;
	}

	const form = new FormData();
	form.append("request", request);
	form.append("fileContent", new Blob([readFileSync(file)], { type: contentTypes[ext] }), path.basename(file));

	const response = await fetch(url, { method: "PATCH", headers: { "x-api-key": key }, body: form });
	const text = await response.text();
	if (!response.ok) {
		fail(`${place.name}: ${response.status} ${text}`);
	}
	let operation;
	try {
		operation = JSON.parse(text).path;
	} catch {
		fail(`${place.name}: unexpected response ${text}`);
	}
	if (typeof operation !== "string" || !operation.startsWith("operations/")) {
		fail(`${place.name}: unexpected response ${text}`);
	}

	// The upload is processed in the background. Poll until it says done.
	for (let attempt = 1; attempt <= 60; attempt++) {
		await new Promise((resolve) => setTimeout(resolve, 2000));
		const poll = await fetch(`${API}/${operation}`, { headers: { "x-api-key": key } });
		const pollText = await poll.text();
		let body;
		try {
			body = JSON.parse(pollText);
		} catch {
			fail(`${place.name}: polling ${operation} gave ${poll.status} ${pollText}`);
		}
		if (!poll.ok) {
			fail(`${place.name}: polling ${operation} gave ${poll.status} ${pollText}`);
		}
		if (body.done) {
			if (body.error) {
				fail(`${place.name}: publish failed: ${body.error.code} ${body.error.message}`);
			}
			// A finished upload that is not published is a saved draft, not a
			// deploy: players still run the old version, so the job must fail.
			if (body.response?.isPublished !== true) {
				fail(
					`${place.name}: version ${body.response?.revisionId} was saved but is not published (isPublished ${body.response?.isPublished}). Players still run the old version`,
				);
			}
			console.log(
				`${place.name}: published version ${body.response?.revisionId} (isPublished ${body.response?.isPublished})`,
			);
			return;
		}
	}
	fail(`${place.name}: ${operation} did not finish in two minutes`);
}

try {
	for (const place of placeIds()) {
		await publish(place);
	}
} catch (error) {
	// Network errors and anything unexpected must still end the job red.
	fail(error instanceof Error ? error.message : String(error));
}
console.log(dryRun ? "publish-place: dry run, nothing was sent" : "publish-place: done");
