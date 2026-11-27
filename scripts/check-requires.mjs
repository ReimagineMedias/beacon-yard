#!/usr/bin/env node
// Fails on a require cycle between the game's modules. Roblox stops a
// module that requires itself through others ("Requested module was
// required recursively"), and it only shows when that code first runs in
// Play. This reads every module in src/server and src/shared, collects the
// sibling and Shared modules it requires, and names any loop.
//
// Usage: node scripts/check-requires.mjs

import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const patterns = [
	/require\(script\.Parent\.(\w+)\)/g,
	/childModule\(\w+, "(\w+)"\)/g,
	/WaitForChild\("(\w+)"\)\)/g,
];

export function graphOf(files) {
	const graph = new Map();
	for (const [name, source] of files) {
		const deps = new Set();
		for (const pattern of patterns) {
			for (const match of source.matchAll(pattern)) {
				deps.add(match[1]);
			}
		}
		graph.set(name, deps);
	}
	return graph;
}

// Every cycle found, as a list of names ending where it started.
export function cycles(graph) {
	const found = [];
	const state = new Map();
	const visit = (name, stack) => {
		if (state.get(name) === "visiting") {
			found.push([...stack.slice(stack.indexOf(name)), name]);
			return;
		}
		if (state.get(name) === "done") {
			return;
		}
		state.set(name, "visiting");
		for (const dep of graph.get(name) ?? []) {
			if (graph.has(dep) && dep !== name) {
				visit(dep, [...stack, name]);
			}
		}
		state.set(name, "done");
	};
	for (const name of graph.keys()) {
		visit(name, []);
	}
	return found;
}

function main() {
	const files = [];
	for (const dir of ["src/server", "src/shared"]) {
		for (const entry of readdirSync(path.join(root, dir))) {
			if (entry.endsWith(".luau") && !entry.includes(".server.") && !entry.includes(".client.")) {
				files.push([entry.replace(/\.luau$/, ""), readFileSync(path.join(root, dir, entry), "utf8")]);
			}
		}
	}
	const found = cycles(graphOf(files));
	if (found.length > 0) {
		for (const cycle of found) {
			console.error(`check-requires: cycle ${cycle.join(" -> ")}`);
		}
		process.exit(1);
	}
	console.log(`check-requires: ${files.length} modules, no require cycle`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	main();
}
