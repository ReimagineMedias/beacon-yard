// Reads account ids from src/shared/Ids.luau and your git-ignored
// src/shared/Ids.local.luau. Ids files are plain "KEY = number," lines, so
// this does not run Luau: it matches that one shape and ignores the rest.
// gen-assets.mjs, publish-place.mjs and set-config.mjs all read ids through
// here, so there is one parser and one meaning of "set".

import { existsSync, readFileSync } from "node:fs";
import path from "node:path";

export function readIds(file) {
	const ids = {};
	if (!existsSync(file)) {
		return ids;
	}
	for (const line of readFileSync(file, "utf8").split("\n")) {
		const match = /^\s*([A-Z][A-Z0-9_]*)\s*=\s*(\d+)\s*,?\s*(--.*)?$/.exec(line);
		if (match) {
			ids[match[1]] = match[2];
		}
	}
	return ids;
}

// The defaults, then your local file on top. localFile defaults to
// Ids.local.luau next to Ids.luau.
export function loadIds(root, localFile) {
	const shared = path.join(root, "src", "shared");
	const defaults = readIds(path.join(shared, "Ids.luau"));
	const local = readIds(localFile ?? path.join(shared, "Ids.local.luau"));
	return { defaults, local, ids: { ...defaults, ...local } };
}

// True for a key whose value is a number other than 0.
export function isSet(ids, key) {
	return ids[key] !== undefined && ids[key] !== "0";
}
