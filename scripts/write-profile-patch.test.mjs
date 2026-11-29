import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import test from "node:test";

const scripts = path.dirname(fileURLToPath(import.meta.url));
const script = path.join(scripts, "write-profile-patch.mjs");
const dir = mkdtempSync(path.join(tmpdir(), "write-profile-patch-"));
test.after(() => rmSync(dir, { recursive: true, force: true }));

// A fetch that answers from MOCK_ENTRY (null means 404) and records nothing
// on the network, so a --send run never leaves the machine.
const preload = path.join(dir, "fake-fetch.mjs");
writeFileSync(
	preload,
	`globalThis.fetch = async (url, init = {}) => {
	if (init.method === "GET") {
		const entry = JSON.parse(process.env.MOCK_ENTRY ?? "null");
		return entry === null ? new Response("{}", { status: 404 }) : new Response(JSON.stringify(entry));
	}
	return new Response(JSON.stringify({ ok: true }));
};
`,
);

function run(args, env = {}) {
	return spawnSync(process.execPath, [script, ...args], { encoding: "utf8", env: { ...process.env, ROBLOX_API_KEY: "", ...env } });
}

function runSend(args, entry) {
	return spawnSync(
		process.execPath,
		["--import", pathToFileURL(preload).href, script, ...args, "--send"],
		{ encoding: "utf8", env: { ...process.env, ROBLOX_API_KEY: "secret-test-key", MOCK_ENTRY: JSON.stringify(entry) } },
	);
}

const good = ["111", "222", "shield-4coin-222", "-36", "Shield sold at 4 coins"];

test("is a dry run by default and needs no key", () => {
	const result = run(good);
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /GET https:\/\/apis\.roblox\.com\/cloud\/v2\/universes\/111\/data-stores\/BeaconYard_Patches\/entries\/u_222/);
	assert.match(result.stdout, /PATCH .*allowMissing=true/);
	assert.match(result.stdout, /"id":"shield-4coin-222","coins":-36/);
	assert.match(result.stdout, /dry run, nothing was sent/);
});

test("never prints the key", () => {
	const result = runSend(good, null);
	assert.equal(result.status, 0, result.stderr);
	assert.doesNotMatch(result.stdout + result.stderr, /secret-test-key/);
	assert.match(result.stdout, /stored shield-4coin-222 for 222/);
});

test("appends to a stored list and sends the etag it read", () => {
	const result = runSend(good, { etag: "e1", value: [{ id: "old", coins: 5, reason: "x" }] });
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /"etag":"e1"/);
	assert.match(result.stdout, /"id":"old".*"id":"shield-4coin-222"/);
});

test("does nothing when the patch id is already stored", () => {
	const result = runSend(good, { etag: "e1", value: [{ id: "shield-4coin-222", coins: -36, reason: "x" }] });
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /already stored/);
	assert.doesNotMatch(result.stdout, /PATCH/);
});

test("refuses --send without a key", () => {
	const result = spawnSync(process.execPath, [script, ...good, "--send"], {
		encoding: "utf8",
		env: { ...process.env, ROBLOX_API_KEY: "" },
	});
	assert.equal(result.status, 1);
	assert.match(result.stderr, /ROBLOX_API_KEY/);
});

test("rejects bad arguments", () => {
	assert.equal(run(["x", "222", "id", "5", "why"]).status, 1);
	assert.equal(run(["111", "222", "bad id", "5", "why"]).status, 1);
	assert.equal(run(["111", "222", "id", "0", "why"]).status, 1);
	assert.equal(run(["111", "222", "id", "1.5", "why"]).status, 1);
	assert.equal(run(["111", "222", "id", "5", "x".repeat(61)]).status, 1);
	assert.equal(run(["111", "222", "id", "5"]).status, 1);
});
