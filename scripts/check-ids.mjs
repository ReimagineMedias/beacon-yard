#!/usr/bin/env node
// Id guard. Account-bound Roblox ids belong in src/shared/Ids.luau (as 0)
// and in your git-ignored Ids.local.luau. This script fails when a file
// anywhere else in the repo holds a number of 9 or more digits or an
// asset URL, because that is almost always a real id that slipped out.
//
// Usage: node scripts/check-ids.mjs [repo-dir]
// It checks tracked files plus new files git does not ignore.

import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import path from "node:path";

const root = path.resolve(process.argv[2] ?? ".");

const ALLOWED = new Set(["src/shared/Ids.luau", "src/shared/Ids.local.luau", "src/shared/Ids.local.example.luau"]);

// Built in two pieces so this file does not trip its own check.
const ASSET_URL = "rbxasset" + "id://";
// Nine or more digits that are not part of a word, a hex hash or a decimal fraction.
const LONG_NUMBER = /(?<![\w.])\d{9,}(?!\w|\.\d)/g;

const listed = execFileSync("git", ["ls-files", "-z", "--cached", "--others", "--exclude-standard"], {
	cwd: root,
	encoding: "utf8",
});
const files = [...new Set(listed.split("\0").filter(Boolean))];

const problems = [];
for (const file of files) {
	if (ALLOWED.has(file)) {
		continue;
	}
	let text;
	try {
		text = readFileSync(path.join(root, file));
	} catch {
		continue; // deleted in the working tree
	}
	if (text.includes(0)) {
		continue; // binary
	}
	const lines = text.toString("utf8").split("\n");
	lines.forEach((line, index) => {
		if (line.includes(ASSET_URL)) {
			problems.push(`${file}:${index + 1}: asset URL outside the Ids files`);
		}
		for (const match of line.matchAll(LONG_NUMBER)) {
			problems.push(`${file}:${index + 1}: ${match[0].length}-digit number ${match[0]} outside the Ids files`);
		}
	});
}

if (problems.length > 0) {
	console.error(problems.join("\n"));
	console.error(
		`\nid guard: ${problems.length} problem(s). Move account ids into src/shared/Ids.luau (default 0) and your Ids.local.luau.`,
	);
	process.exit(1);
}
console.log(`id guard: ${files.length} files clean`);
