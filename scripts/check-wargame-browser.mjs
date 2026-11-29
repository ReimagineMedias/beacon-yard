// Checks the committed browser bundle of the war-game.
//   1. dist/season-wargame.luau is up to date: `bundle-wargame --check`
//      regenerates it in memory and compares (this needs no runner).
//   2. It runs in the course's browser Luau runner (the node harness) and
//      prints nothing by itself.
//   3. Its demo (build/season-wargame.demo.luau, written by `bundle-wargame
//      --demo`: the prelude plus calls that print days 1 to 3 with the pass
//      sample) prints the same dashboards as
//      `lune run scripts/lune/season-wargame scripts/lune/wargame-samples/pass.luau --day 3`,
//      and, for preview's season argument, the same as that command with
//      `--season scripts/lune/wargame-samples/season2.json`. Rows with
//      SeasonPlan problems and another season id come back as a message.
// The runner is a separate checkout: it looks for ../.staging/luau-runner, or
// LUAU_RUNNER. If it is missing, steps 2 and 3 say so and skip (exit 0).
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
const lune = (...args) => execFileSync("lune", ["run", ...args], { cwd: root, encoding: "utf8" });

try {
	lune("scripts/lune/bundle-wargame", "--check");
} catch (error) {
	assert.fail(`${error.stdout ?? ""}${error.stderr ?? ""}`.trim() || "dist/season-wargame.luau is out of date");
}
const runner = resolve(process.env.LUAU_RUNNER ?? resolve(root, "../.staging/luau-runner"));
const harness = resolve(runner, "test/node-run.mjs");
if (!existsSync(harness)) {
	console.log(`check-wargame-browser: skipped, no luau-runner at ${runner} (set LUAU_RUNNER)`);
	process.exit(0);
}

const inRunner = (file) =>
	execFileSync(process.execPath, [harness, resolve(root, file)], { cwd: runner, encoding: "utf8" });

// The prelude alone defines the global and prints nothing.
const quiet = inRunner("dist/season-wargame.luau");
assert.match(quiet, /^status=0 /m, quiet);
assert.doesNotMatch(quiet, /^\[(print|warn|error)\]/m, quiet);

lune("scripts/lune/bundle-wargame", "--demo");
const browser = inRunner("build/season-wargame.demo.luau");
assert.match(browser, /^status=0 /m, browser);
assert.doesNotMatch(browser, /^\[error\]/m, browser);
// The harness prefixes each print with "[print] " and ends with a status line.
const printed = browser
	.replace(/\r/g, "")
	.split("\n")
	.filter((line) => !line.startsWith("status="))
	.map((line) => line.replace(/^\[print\] /, ""))
	.join("\n");
const [stockBrowser, afterStock = ""] = printed.split("\nSEASON2\n");
const [ownBrowser, afterOwn = ""] = afterStock.split("\nBAD SEASON\n");
const [badBrowser, otherBrowser = ""] = afterOwn.split("\nOTHER ID\n");
const fromBrowser = stockBrowser.trim();

const fromLune = lune("scripts/lune/season-wargame", "scripts/lune/wargame-samples/pass.luau", "--day", "3")
	.replace(/\r/g, "")
	.trim();
assert.equal(fromBrowser, fromLune, "the browser runner and Lune print different dashboards");
console.log(`check-wargame-browser: days 1 to 3 match Lune (${fromLune.split("\n").length} lines)`);

const ownLune = lune(
	"scripts/lune/season-wargame",
	"scripts/lune/wargame-samples/pass.luau",
	"--season",
	"scripts/lune/wargame-samples/season2.json",
	"--day",
	"3",
)
	.replace(/\r/g, "")
	.split("\n")
	.filter((line) => !line.startsWith("WARGAME season:"))
	.join("\n")
	.trim();
assert.equal(ownBrowser.trim(), ownLune, "preview with your own rows and Lune --season print different dashboards");
assert.equal(
	badBrowser.trim(),
	"season s02: its beats span 9 days, but a season needs at least 14",
	"invalid rows must come back as the SeasonPlan problems",
);
assert.match(otherBrowser, /^season s02 is not in the stock draft/, "another season id must be a message");
console.log("check-wargame-browser: preview takes your own rows, reports their problems and refuses another id");
