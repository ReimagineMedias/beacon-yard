#!/usr/bin/env node
// Action pin guard. A tag such as @v4 can be moved to new code by whoever
// controls that action's repository, so every third-party `uses:` in a
// workflow must name a full 40-character commit SHA (put the tag in a
// comment after it). Local actions (./path) and docker:// refs are skipped.
//
// Usage: node scripts/check-actions-pinned.mjs [repo-dir]

import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";

const root = path.resolve(process.argv[2] ?? ".");
const dir = path.join(root, ".github", "workflows");

const problems = [];
for (const name of readdirSync(dir).filter((f) => /\.ya?ml$/.test(f))) {
	readFileSync(path.join(dir, name), "utf8")
		.split(/\r?\n/)
		.forEach((line, i) => {
			const m = line.match(/^\s*(?:-\s+)?uses:\s*([^\s#]+)/);
			if (!m) return;
			const ref = m[1].replace(/^["']|["']$/g, "");
			if (ref.startsWith("./") || ref.startsWith("docker://")) return;
			if (!/@[0-9a-f]{40}$/.test(ref)) problems.push(`.github/workflows/${name}:${i + 1}: ${ref} is not pinned to a 40-character SHA`);
		});
}

if (problems.length > 0) {
	console.error(problems.join("\n"));
	process.exit(1);
}
console.log("check-actions-pinned: every action is pinned to a commit SHA");
