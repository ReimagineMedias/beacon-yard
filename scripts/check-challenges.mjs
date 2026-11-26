// Checks that challenges/ is consistent:
//   1. every challenge file has exactly one row in challenges/README.md
//   2. every README row name is a real challenge or a checklist with a solution
//   3. every challenge has a solution in challenges/solutions/
//   4. every learner file (work/*.luau, *_work, *_branch, *_record) is read by a test
// A challenge is challenges/<name>.luau that is not a learner file. The
// capstone_* challenges share challenges/solutions/capstone.md.
import { execFileSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "challenges");
const LEARNER_SUFFIX = /_(work|branch|record)$/;
const problems = [];

const topLevel = readdirSync(root, { withFileTypes: true })
	.filter((e) => e.isFile() && e.name.endsWith(".luau"))
	.map((e) => e.name.replace(/\.luau$/, ""));
const challenges = topLevel.filter((n) => !LEARNER_SUFFIX.test(n));
const learnerFiles = [
	...topLevel.filter((n) => LEARNER_SUFFIX.test(n)).map((n) => `${n}.luau`),
	...readdirSync(join(root, "work")).filter((n) => n.endsWith(".luau")).map((n) => `work/${n}`),
];
const solutions = new Set(
	readdirSync(join(root, "solutions")).filter((n) => n.endsWith(".md")).map((n) => n.replace(/\.md$/, "")),
);

// README rows: the first cell lists backticked challenge names.
const readme = readFileSync(join(root, "README.md"), "utf8").replace(/\r/g, "");
const rowCount = new Map();
for (const line of readme.split("\n")) {
	if (!line.startsWith("| `")) continue;
	const cells = line.split("|").map((c) => c.trim());
	const first = cells[1] ?? "";
	const names = [...first.matchAll(/`([^`]+)`/g)].map((m) => m[1]);
	if (names.length === 0 || cells.length < 5 || !/`(m\d\d-[a-z0-9-]+|track\/[a-z0-9-]+)`/.test(cells[2] ?? "") || (cells[3] ?? "") === "") {
		problems.push(`README row needs a name, a start tag and a description: ${line.slice(0, 80)}`);
		continue;
	}
	for (const name of names) rowCount.set(name, (rowCount.get(name) ?? 0) + 1);
}

// The m14 capstone projects share four solution guides; the older capstone_* share capstone.md.
const capstoneSolutions = {
	capstone_swarm: "capstone-yard-extensions",
	capstone_daily_profile: "capstone-yard-extensions",
	capstone_cosmetic_trail: "capstone-trail-ui",
	capstone_catalog: "capstone-systems",
	capstone_party_queue: "capstone-systems",
	capstone_ship: "capstone-ship",
};
const solutionFor = (name) =>
	capstoneSolutions[name] ?? (name.startsWith("capstone_") ? "capstone" : name);

for (const name of challenges) {
	const rows = rowCount.get(name) ?? 0;
	if (rows !== 1) problems.push(`challenges/${name}.luau has ${rows} README rows, expected 1`);
	if (!solutions.has(solutionFor(name))) problems.push(`challenges/${name}.luau has no challenges/solutions/${solutionFor(name)}.md`);
}
for (const name of rowCount.keys()) {
	if (!challenges.includes(name) && !solutions.has(solutionFor(name))) {
		problems.push(`README names \`${name}\`, which has neither a challenge file nor a solution`);
	}
}
// A solution with no challenge file is a checklist: it needs a README row.
for (const name of solutions) {
	const covered = challenges.some((c) => solutionFor(c) === name);
	if (!covered && (rowCount.get(name) ?? 0) !== 1) {
		problems.push(`challenges/solutions/${name}.md is a checklist and needs exactly one README row`);
	}
}

const tests = challenges.map((n) => readFileSync(join(root, `${n}.luau`), "utf8")).join("\n");
for (const file of learnerFiles) {
	const base = file.replace(/^work\//, "").replace(/\.luau$/, "");
	if (!tests.includes(`"${base}"`)) problems.push(`challenges/${file} is not referenced by any challenge test`);
}

if (problems.length > 0) {
	console.error(`check-challenges: ${problems.length} problem(s)`);
	for (const p of problems) console.error(`  ${p}`);
	process.exit(1);
}
console.log(`check-challenges: ${challenges.length} challenges, ${learnerFiles.length} learner files, ${solutions.size} solutions, all consistent`);

if (process.argv.includes("--pass-codes")) {
	execFileSync(process.execPath, [fileURLToPath(new URL("./check-pass-codes.mjs", import.meta.url))], { stdio: "inherit" });
}
