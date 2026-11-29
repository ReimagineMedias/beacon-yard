#!/usr/bin/env node
// Stores a profile patch for one player: a coin repair that DataService
// applies when that player's profile next loads (ProfilePatches). This is
// the safe restore after an incident. Never write the profile itself: a
// server may hold it open, and its next save would overwrite the write.
//
// Usage:
//   node scripts/write-profile-patch.mjs <universeId> <userId> <patchId> <coins> <reason> [--send]
//
//   universeId  the experience id (digits)
//   userId      the player's UserId (digits)
//   patchId     unique name of this repair, like shield-4coin-<userId>. A
//               patch with an id the profile already applied does nothing
//   coins       the change to the balance: -36 takes 36 back, 50 gives 50
//   reason      a short phrase for the profile_patch_applied log event
//   --dry-run   print the requests and stop (this is the default)
//   --send      really send the requests. Without it nothing leaves this machine
//
// The patch goes into the DataStore BeaconYard_Patches (Config.PATCH_STORE_NAME),
// key u_<userId>, a list. The script reads the list, adds the patch (and does
// nothing if the id is already in it), and writes it back with the etag it
// read, so a patch someone else added in between is not lost.
//
// The API key comes from the ROBLOX_API_KEY environment variable and is
// never printed. It needs the universe-datastores.objects:read, :create and
// :update scopes for this experience. Needs Node 18 or newer, for fetch.

const STORE = "BeaconYard_Patches";
const MAX_TEXT = 60;

function fail(message) {
	console.error(`write-profile-patch: ${message}`);
	process.exit(1);
}

const args = process.argv.slice(2);
const send = args.includes("--send");
if (send && args.includes("--dry-run")) {
	fail("use --send or --dry-run, not both");
}
const positional = args.filter((arg) => !arg.startsWith("--"));
const unknown = args.filter((arg) => arg.startsWith("--") && arg !== "--send" && arg !== "--dry-run");
if (unknown.length > 0) {
	fail(`unknown option ${unknown[0]}`);
}
if (positional.length !== 5) {
	fail("usage: write-profile-patch.mjs <universeId> <userId> <patchId> <coins> <reason> [--send]");
}
const [universe, userId, patchId, coinsText, reason] = positional;

if (!/^\d+$/.test(universe)) {
	fail("universeId must be digits");
}
if (!/^\d+$/.test(userId)) {
	fail("userId must be digits");
}
if (!/^[A-Za-z0-9_.-]{1,60}$/.test(patchId)) {
	fail(`patchId must be 1 to ${MAX_TEXT} letters, digits, _ . or -`);
}
if (!/^-?\d+$/.test(coinsText) || Number(coinsText) === 0) {
	fail("coins must be a whole number other than 0");
}
if (reason.length < 1 || reason.length > MAX_TEXT) {
	fail(`reason must be 1 to ${MAX_TEXT} characters`);
}
const patch = { id: patchId, coins: Number(coinsText), reason };

const key = process.env.ROBLOX_API_KEY;
if (send && !key) {
	fail("set the ROBLOX_API_KEY environment variable");
}

const entryId = `u_${userId}`;
const base = `https://apis.roblox.com/cloud/v2/universes/${universe}/data-stores/${STORE}/entries`;
const entryUrl = `${base}/${encodeURIComponent(entryId)}`;

async function call(method, url, body) {
	console.log(`${method} ${url}`);
	if (body !== undefined) {
		console.log(JSON.stringify(body));
	}
	if (!send) {
		return undefined;
	}
	const response = await fetch(url, {
		method,
		headers: { "x-api-key": key, "Content-Type": "application/json" },
		body: body === undefined ? undefined : JSON.stringify(body),
	});
	const text = await response.text();
	if (response.status === 404 && method === "GET") {
		return null;
	}
	if (!response.ok) {
		fail(`${response.status} ${text}`);
	}
	return JSON.parse(text);
}

const current = await call("GET", entryUrl);
let list = [];
let etag;
if (current) {
	if (!Array.isArray(current.value)) {
		fail(`${entryId} in ${STORE} is not a list; check it by hand`);
	}
	list = current.value;
	etag = current.etag;
}
if (list.some((row) => row && row.id === patch.id)) {
	console.log(`write-profile-patch: ${patch.id} is already stored for ${userId}, nothing to do`);
	process.exit(0);
}
list = [...list, patch];

const body = { value: list };
if (etag) {
	body.etag = etag;
}
await call("PATCH", `${entryUrl}?allowMissing=true`, send ? body : { ...body, etag: "<etag from the GET, if the entry exists>" });
console.log(
	send
		? `write-profile-patch: stored ${patch.id} for ${userId}; it applies when that player's profile next loads`
		: "write-profile-patch: dry run, nothing was sent (add --send to send)",
);
