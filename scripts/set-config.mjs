#!/usr/bin/env node
// Changes Experience Config values through Open Cloud: stage a draft, then
// publish it. Running servers pick the new values up in about a minute, so
// this is how the Scrap Rush event gets switched on and off with no new
// version of the game. FlagService reads the values.
//
// Usage:
//   node scripts/set-config.mjs scrap_rush=true scrap_rush_multiplier=2 [options]
//
//   key=value      one config entry. true and false become booleans, a
//                  number becomes a number, {...} or [...] is parsed as
//                  JSON, and anything else is a string
//   --message TXT  the note shown in the config's History on the Creator Hub
//   --gradual      roll out over 15 minutes instead of at once
//   --universe ID  the experience id. Otherwise ROBLOX_UNIVERSE_ID, then
//                  UNIVERSE_ID in src/shared/Ids.local.luau
//   --dry-run      print the requests and stop. No key is needed
//
// The API key comes from the ROBLOX_API_KEY environment variable and is
// never printed. It needs the universe:write scope for this experience.
// A draft only changes the keys you send, so every other config is left
// alone. See "Deploying" in the README.
//
// Needs Node 18 or newer, for fetch.

import path from "node:path";
import { fileURLToPath } from "node:url";
import { loadIds } from "./lib/ids.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

function fail(message) {
	console.error(`set-config: ${message}`);
	process.exit(1);
}

const args = process.argv.slice(2);
const flags = new Set(["--dry-run", "--gradual"]);
const withValue = new Set(["--message", "--universe"]);
const options = {};
const entries = {};
for (let index = 0; index < args.length; index++) {
	const arg = args[index];
	if (flags.has(arg)) {
		options[arg] = true;
	} else if (withValue.has(arg)) {
		options[arg] = args[++index];
		if (!options[arg]) {
			fail(`${arg} needs a value`);
		}
	} else if (arg.startsWith("--")) {
		fail(`unknown option ${arg}`);
	} else {
		const split = arg.indexOf("=");
		if (split < 1) {
			fail(`'${arg}' is not key=value`);
		}
		entries[arg.slice(0, split)] = parseValue(arg.slice(split + 1));
	}
}
if (Object.keys(entries).length === 0) {
	fail("give at least one key=value, for example scrap_rush=true");
}

function parseValue(text) {
	if (text === "true") return true;
	if (text === "false") return false;
	if (/^-?\d+(\.\d+)?$/.test(text)) return Number(text);
	if (text.startsWith("{") || text.startsWith("[")) {
		try {
			return JSON.parse(text);
		} catch {
			fail(`'${text}' looks like JSON but does not parse`);
		}
	}
	return text;
}

const universe = options["--universe"] ?? process.env.ROBLOX_UNIVERSE_ID ?? loadIds(root).ids.UNIVERSE_ID;
if (!universe || universe === "0" || !/^\d+$/.test(universe)) {
	fail("no experience id. Use --universe, ROBLOX_UNIVERSE_ID, or UNIVERSE_ID in Ids.local.luau");
}

const dryRun = options["--dry-run"] === true;
const key = process.env.ROBLOX_API_KEY;
if (!dryRun && !key) {
	fail("set the ROBLOX_API_KEY environment variable");
}

const base = `https://apis.roblox.com/creator-configs-public-api/v1/configs/universes/${universe}/repositories/InExperienceConfig`;
const message = options["--message"] ?? `Set ${Object.keys(entries).join(", ")}`;
const strategy = options["--gradual"] ? "GradualRollout" : "Immediate";

async function send(method, url, body) {
	console.log(`${method} ${url}`);
	console.log(JSON.stringify(body));
	if (dryRun) {
		return { draftHash: "<draftHash from the draft response>" };
	}
	const response = await fetch(url, {
		method,
		headers: { "x-api-key": key, "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});
	const text = await response.text();
	if (!response.ok) {
		fail(`${response.status} ${text}`);
	}
	return JSON.parse(text);
}

// PATCH changes only the keys sent. The draft's hash says which draft to
// publish, so a change someone else staged in between is not published by
// accident.
const draft = await send("PATCH", `${base}/draft`, { entries });
if (!draft.draftHash) {
	fail("the draft response has no draftHash");
}
const published = await send("POST", `${base}/publish`, {
	draftHash: draft.draftHash,
	message,
	deploymentStrategy: strategy,
});
console.log(
	dryRun
		? "set-config: dry run, nothing was sent"
		: `set-config: published config version ${published.configVersion ?? "(unknown)"}`,
);
