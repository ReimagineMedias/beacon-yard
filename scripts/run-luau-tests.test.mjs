import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import test from "node:test";
import { verdict } from "./run-luau-tests.mjs";

const scripts = path.dirname(fileURLToPath(import.meta.url));
const created = {
	body: { path: "universes/1/places/2/versions/3/luau-execution-sessions/s/tasks/t", state: "QUEUED" },
};
const logs = (messages) => ({ body: { luauExecutionSessionTaskLogs: [{ messages }] } });

// Runs the real script against a scripted fake of Open Cloud.
function run(scenario) {
	return spawnSync(
		process.execPath,
		[
			"--import",
			pathToFileURL(path.join(scripts, "lib", "mock-luau-execution.mjs")).href,
			path.join(scripts, "run-luau-tests.mjs"),
			"1",
			"2",
			"3",
		],
		{ encoding: "utf8", env: { ...process.env, ROBLOX_API_KEY: "test-key", MOCK_LUAU: JSON.stringify(scenario) } },
	);
}

test("passes when the task completes and the logs say the suite passed", () => {
	const result = run({
		create: created,
		polls: [{ body: { state: "PROCESSING" } }, { body: { state: "COMPLETE" } }],
		logs: logs(["UNIT SUITE DONE: 300 tests passed"]),
	});
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /run-luau-tests: passed/);
});

test("fails a complete task whose logs report failures", () => {
	const result = run({
		create: created,
		polls: [{ body: { state: "COMPLETE" } }],
		logs: logs(["UNIT SUITE FAILED: 2 tests failed, 1 suites failed", "UNIT SUITE DONE"]),
	});
	assert.equal(result.status, 1);
	assert.match(result.stderr, /failed specs/);
});

test("fails a silent task", () => {
	const result = run({ create: created, polls: [{ body: { state: "COMPLETE" } }], logs: logs([]) });
	assert.equal(result.status, 1);
	assert.match(result.stderr, /never say UNIT SUITE DONE/);
});

test("fails a task that ended FAILED", () => {
	const result = run({
		create: created,
		polls: [{ body: { state: "FAILED", error: { code: "SCRIPT_ERROR", message: "boom" } } }],
		logs: logs(["UNIT SUITE DONE"]),
	});
	assert.equal(result.status, 1);
	assert.match(result.stderr, /task ended FAILED/);
});

test("verdict reads a custom pass line, as the smoke task prints", () => {
	assert.equal(verdict("COMPLETE", ["SMOKE DONE"], "SMOKE DONE", "SMOKE FAILED").ok, true);
	assert.equal(verdict("COMPLETE", ["SMOKE FAILED: 1", "SMOKE DONE"], "SMOKE DONE", "SMOKE FAILED").ok, false);
});

test("verdict needs COMPLETE and the pass line", () => {
	assert.equal(verdict("COMPLETE", ["UNIT SUITE DONE: 1 tests passed"]).ok, true);
	assert.equal(verdict("CANCELLED", ["UNIT SUITE DONE"]).ok, false);
});

test("dry run prints the request and needs no key", () => {
	const result = spawnSync(process.execPath, [path.join(scripts, "run-luau-tests.mjs"), "1", "2", "3", "--dry-run"], {
		encoding: "utf8",
		env: { ...process.env, ROBLOX_API_KEY: "" },
	});
	assert.equal(result.status, 0, result.stderr);
	assert.match(result.stdout, /luau-execution-session-tasks/);
});
