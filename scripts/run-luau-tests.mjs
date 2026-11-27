#!/usr/bin/env node
// Runs a Luau script on a real Roblox server through Open Cloud's Luau
// execution API, and fails unless the script's logs say the suite passed.
// CI uses it for the Jest specs: build test.project.json, publish it to a
// test place (publish-place.mjs), then run tasks/run-specs.luau against
// that version.
//
// Usage:
//   node scripts/run-luau-tests.mjs <universeId> <placeId> <version> [--script FILE]
//     [--pass-line TEXT] [--fail-line TEXT] [--dry-run]
//
//   --script     the Luau to run (default tasks/run-specs.luau)
//   --pass-line  the log line that means passed (default UNIT SUITE DONE);
//                tasks/smoke.luau prints SMOKE DONE
//   --fail-line  a log line that means failed (default UNIT SUITE FAILED)
//
// The key comes from ROBLOX_API_KEY and is never printed. It needs
// universe.place.luau-execution-session:write on the test experience.
//
// A task can end COMPLETE with failed checks in it, so the verdict reads
// both: the state must be COMPLETE and the logs must contain PASS_LINE and
// no FAIL_LINE. Silence is a failure.

import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const API = "https://apis.roblox.com/cloud/v2";
export const PASS_LINE = "UNIT SUITE DONE";
export const FAIL_LINE = "UNIT SUITE FAILED";

function fail(message) {
	console.error(`run-luau-tests: ${message}`);
	process.exit(1);
}

// The verdict from a finished task and its log lines. Exported for tests.
export function verdict(state, lines, passLine = PASS_LINE, failLine = FAIL_LINE) {
	if (state !== "COMPLETE") {
		return { ok: false, reason: `task ended ${state}` };
	}
	if (lines.some((line) => line.includes(failLine))) {
		return { ok: false, reason: "the logs report failed specs" };
	}
	if (!lines.some((line) => line.includes(passLine))) {
		return { ok: false, reason: `the logs never say ${passLine}` };
	}
	return { ok: true, reason: "passed" };
}

async function call(url, init, key) {
	const response = await fetch(url, { ...init, headers: { ...(init.headers ?? {}), "x-api-key": key } });
	const text = await response.text();
	let body;
	try {
		body = JSON.parse(text);
	} catch {
		fail(`${init.method ?? "GET"} ${url} gave ${response.status} ${text}`);
	}
	if (!response.ok) {
		fail(`${init.method ?? "GET"} ${url} gave ${response.status} ${text}`);
	}
	return body;
}

async function main() {
	const args = process.argv.slice(2);
	const dryRun = args.includes("--dry-run");
	const valueOf = (name, fallback) => {
		const index = args.indexOf(name);
		return index >= 0 ? args[index + 1] : fallback;
	};
	const withValue = new Set(["--script", "--pass-line", "--fail-line"]);
	const scriptFile = valueOf("--script", path.join(root, "tasks", "run-specs.luau"));
	const passLine = valueOf("--pass-line", PASS_LINE);
	const failLine = valueOf("--fail-line", FAIL_LINE);
	const positional = args.filter((arg, index) => !arg.startsWith("--") && !withValue.has(args[index - 1]));
	const [universeId, placeId, version] = positional;
	if (![universeId, placeId, version].every((value) => /^\d+$/.test(value ?? ""))) {
		fail("usage: run-luau-tests.mjs <universeId> <placeId> <version> [--script FILE] [--dry-run]");
	}
	const script = readFileSync(scriptFile, "utf8");
	const url = `${API}/universes/${universeId}/places/${placeId}/versions/${version}/luau-execution-session-tasks`;
	console.log(`POST ${url} (script ${path.basename(scriptFile)}, ${script.length} characters, timeout 300s)`);
	if (dryRun) {
		return;
	}
	const key = process.env.ROBLOX_API_KEY;
	if (!key) {
		fail("set ROBLOX_API_KEY");
	}

	const created = await call(
		url,
		{
			method: "POST",
			headers: { "content-type": "application/json" },
			body: JSON.stringify({ script, timeout: "300s" }),
		},
		key,
	);
	if (typeof created.path !== "string") {
		fail(`unexpected response ${JSON.stringify(created)}`);
	}

	let task = created;
	for (let attempt = 1; attempt <= 180 && (task.state === "QUEUED" || task.state === "PROCESSING"); attempt++) {
		await new Promise((resolve) => setTimeout(resolve, 2000));
		task = await call(`${API}/${created.path}`, {}, key);
	}
	console.log(`task ${task.state}`);
	if (task.error) {
		console.log(`error: ${JSON.stringify(task.error)}`);
	}

	const logs = await call(`${API}/${created.path}/logs`, {}, key);
	const lines = (logs.luauExecutionSessionTaskLogs ?? []).flatMap((log) => log.messages ?? []);
	for (const line of lines) {
		console.log(`| ${line}`);
	}
	const result = verdict(task.state, lines, passLine, failLine);
	if (!result.ok) {
		fail(result.reason);
	}
	console.log("run-luau-tests: passed");
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	await main();
}
