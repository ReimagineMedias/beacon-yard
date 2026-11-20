import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
const course = resolve(process.env.COURSE_REPO ?? resolve(root, "../roblox-dev-masterclass"));
const runner = resolve(process.env.LUAU_RUNNER ?? resolve(root, "../.staging/luau-runner"));
const gameIds = readdirSync(resolve(root, "challenges"))
	.filter((name) => name.endsWith(".luau") && !/_(?:work|branch|record)\.luau$/.test(name))
	.map((name) => name.slice(0, -5));

// Use the site's MDX parser and pass-code implementation, not a second JS port.
const vectors = JSON.parse(execFileSync(process.execPath, ["--import", "tsx", "--input-type=module", "-e", `
	import { readdirSync, readFileSync } from "node:fs";
	import { join } from "node:path";
	import { analyzeLesson } from "./src/lib/content/analyze.ts";
	import { passCodeFor } from "./src/lib/pass-code.ts";
	const ids = new Set(JSON.parse(process.argv[1]));
	let lessonChallenges = 0;
	for (const entry of readdirSync("../content", { recursive: true, withFileTypes: true })) {
		if (!entry.isFile() || !entry.name.endsWith(".mdx")) continue;
		for (const block of analyzeLesson(readFileSync(join(entry.parentPath, entry.name), "utf8")).blocks) {
			if (block.name !== "Challenge") continue;
			if (typeof block.props.id !== "string") throw new Error("Missing challenge ID in " + entry.name);
			ids.add(block.props.id);
			lessonChallenges++;
		}
	}
	if (lessonChallenges === 0) throw new Error("No lesson challenges found");
	console.log(JSON.stringify([...ids].sort().map((id) => [id, passCodeFor(id)])));
`, JSON.stringify([...gameIds, "unicode-é-🚀"])], {
	cwd: resolve(course, "site"),
	encoding: "utf8",
}));

const read = (file) => readFileSync(resolve(root, file), "utf8");
function runLuau(input) {
	const output = execFileSync(process.execPath, [resolve(runner, "test/node-run.mjs"), "-", "--no-prelude"], {
		cwd: runner,
		input,
		encoding: "utf8",
	});
	assert.match(output, /^status=0 /m, output);
	return output;
}

const loadPassCode = `local passCodeFor = (function()\n${read("tests/PassCode.luau")}\nend)()\n`;
const printCodes = vectors.map(([id]) => `print(passCodeFor(${JSON.stringify(id)}))`).join("\n");
const codesFrom = (output, prefix = "") =>
	[...output.matchAll(new RegExp(`^\\[print\\] ${prefix}(BY-[0-9A-Z]{4}-[0-9A-Z]{4})$`, "gm"))].map((match) => match[1]);
const actual = codesFrom(runLuau(loadPassCode + printCodes));
assert.equal(actual.length, vectors.length, "Luau should print one code per challenge ID");
for (const [index, [id, expected]] of vectors.entries()) {
	assert.equal(actual[index], expected, id);
}

const log = runLuau(`${loadPassCode}
	local player = { CameraMinZoomDistance = 12, CameraMaxZoomDistance = 70 }
	local game = { GetService = function() return player end }
	local platform = (function()
	${read("challenges/platform.luau")}
	end)()
	platform.name = "platform display name"
	local function module(value)
		return { value = value, IsA = function(_, class) return class == "ModuleScript" end }
	end
	local tests = {
		PassCode = module(passCodeFor),
		platform = module(platform),
		empty = module({ name = "empty", run = function() end }),
	}
	tests.challenges = { FindFirstChild = function(_, name) return tests[name] end }
	local script = { Parent = { WaitForChild = function(_, name) return tests[name] end } }
	local function require(mod) return mod.value end
	local runChallenge = (function()
	${read("tests/RunChallenge.luau")}
	end)()
	assert(not runChallenge("platform", "studio-hello"), "one failed check must fail the challenge")
	assert(not runChallenge("empty"), "no checks must not pass")
	player.CameraMaxZoomDistance = 80
	assert(runChallenge("platform"))
	assert(runChallenge("platform", "studio-hello"))
`);
const expected = new Map(vectors);
assert.deepEqual(
	codesFrom(log, "PASS CODE: "),
	[expected.get("platform"), expected.get("studio-hello")],
	"Print the test ID's code by default, honor the lesson ID, and print only on a full pass",
);
console.log(`check-pass-codes: ${vectors.length} matching vectors; full, partial and empty challenge verdicts checked`);
