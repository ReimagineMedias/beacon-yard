import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import test from "node:test";

const scripts = path.dirname(fileURLToPath(import.meta.url));
const dir = mkdtempSync(path.join(tmpdir(), "publish-place-"));
const place = path.join(dir, "place.rbxlx");
writeFileSync(place, "<roblox></roblox>");
test.after(() => rmSync(dir, { recursive: true, force: true }));

const accepted = { status: 200, body: { path: "operations/abc" } };

// Runs the real script against a scripted fake of Open Cloud.
function publish(scenario, extraArgs = []) {
	return spawnSync(
		process.execPath,
		[
			"--import",
			pathToFileURL(path.join(scripts, "lib", "mock-fetch.mjs")).href,
			path.join(scripts, "publish-place.mjs"),
			"12345",
			place,
			...extraArgs,
		],
		{ encoding: "utf8", env: { ...process.env, ROBLOX_API_KEY: "test-key", MOCK_PUBLISH: JSON.stringify(scenario) } },
	);
}

test("exits 0 when the version is published", () => {
	const result = publish({
		upload: accepted,
		polls: [{ body: { done: false } }, { body: { done: true, response: { revisionId: "7", isPublished: true } } }],
	});
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /published version 7 \(isPublished true\)/);
	assert.match(result.stdout, /publish-place: done/);
});

test("exits non-zero when the operation finishes with isPublished false", () => {
	const result = publish({
		upload: accepted,
		polls: [{ body: { done: true, response: { revisionId: "7", isPublished: false } } }],
	});
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /not published/);
	assert.doesNotMatch(result.stdout, /publish-place: done/);
});

test("exits non-zero when the finished operation has no response", () => {
	const result = publish({ upload: accepted, polls: [{ body: { done: true } }] });
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /not published/);
});

test("exits non-zero when the operation reports an error", () => {
	const result = publish({
		upload: accepted,
		polls: [{ body: { done: true, error: { code: 9, message: "place is archived" } } }],
	});
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /place is archived/);
});

test("exits non-zero when the upload is rejected", () => {
	const result = publish({ upload: { status: 403, body: { message: "forbidden" } }, polls: [] });
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /403/);
});

test("exits non-zero when the upload answer is not an operation", () => {
	const result = publish({ upload: { status: 200, body: "<html>oops</html>" }, polls: [] });
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /unexpected response/);
});

test("exits non-zero when polling gets a non-JSON answer", () => {
	const result = publish({ upload: accepted, polls: [{ status: 502, body: "bad gateway" }] });
	assert.notEqual(result.status, 0);
	assert.match(result.stderr, /502/);
});

test("a dry run sends nothing and exits 0", () => {
	const result = publish({}, ["--dry-run"]);
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /dry run, nothing was sent/);
});
