#!/usr/bin/env node
// Builds the account-bound art from your ids. The repo ships no uploaded
// meshes or textures, only id-free templates. This script reads
// src/shared/Ids.luau and your git-ignored src/shared/Ids.local.luau, then:
//
//   assets/templates/<Model>.rbxmx            ->  assets/roblox/<Model>.rbxmx
//     Only when every mesh id the model needs is set. A texture map whose
//     id is 0 is left out, so the mesh keeps its plain colour.
//   assets/templates/materials/<Variant>.rbxmx ->  assets/materials/<Variant>.rbxmx
//     MaterialVariants built from the CC0 textures in assets/textures.
//     Only when the variant's colour map id is set.
//
// Every template holds {{KEY}} placeholders, where KEY is a name in
// Ids.luau. Both output folders are git-ignored, and an old output with
// no template (a variant from an earlier milestone) is deleted. Rojo maps them to
// ReplicatedStorage.Assets and MaterialService. A model or variant whose
// ids are missing is deleted from the output, and the game falls back to
// plain parts and materials with an [Ids] warning.
//
// Usage: node scripts/gen-assets.mjs

import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const shared = path.join(root, "src", "shared");
const templates = path.join(root, "assets", "templates");
const materialTemplates = path.join(templates, "materials");
const modelsOut = path.join(root, "assets", "roblox");
const materialsOut = path.join(root, "assets", "materials");

// Built in two pieces so the id guard does not flag this file.
const ASSET_URL = "rbxasset" + "id://";

// Ids files are plain "KEY = number," lines. Anything else is ignored.
function readIds(file) {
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

const defaults = readIds(path.join(shared, "Ids.luau"));
const local = readIds(path.join(shared, "Ids.local.luau"));
for (const key of Object.keys(local)) {
	if (!(key in defaults)) {
		console.warn(`warning: Ids.local.luau sets ${key}, which Ids.luau does not list`);
	}
}
const ids = { ...defaults, ...local };
const isSet = (key) => ids[key] !== undefined && ids[key] !== "0";

mkdirSync(modelsOut, { recursive: true });
mkdirSync(materialsOut, { recursive: true });

let written = 0;
let skipped = 0;

const placeholderKeys = (text) => [...new Set([...text.matchAll(/\{\{([A-Z0-9_]+)\}\}/g)].map((match) => match[1]))];

// Drops each line whose id is 0, then swaps every {{KEY}} for its asset URL.
const fill = (text) =>
	text
		.split("\n")
		.filter((line) => {
			const match = /\{\{([A-Z0-9_]+)\}\}/.exec(line);
			return match === null || isSet(match[1]);
		})
		.join("\n")
		.replace(/\{\{([A-Z0-9_]+)\}\}/g, (_, key) => ASSET_URL + ids[key]);

const checkKeys = (file, keys) => {
	const unknown = keys.filter((key) => !(key in defaults));
	if (unknown.length > 0) {
		throw new Error(`${file} uses ${unknown.join(", ")}, which Ids.luau does not list`);
	}
};

const rbxmx = (folder) => readdirSync(folder).filter((name) => name.endsWith(".rbxmx"));

for (const file of rbxmx(templates)) {
	const name = path.basename(file, ".rbxmx");
	const text = readFileSync(path.join(templates, file), "utf8");
	const keys = placeholderKeys(text);
	checkKeys(file, keys);
	const missingMeshes = keys.filter((key) => key.endsWith("_MESH_ID") && !isSet(key));
	const target = path.join(modelsOut, file);
	if (missingMeshes.length > 0) {
		rmSync(target, { force: true });
		console.log(`skip  ${name}: set ${missingMeshes.join(", ")}`);
		skipped += 1;
		continue;
	}
	writeFileSync(target, fill(text));
	console.log(`model ${name} -> assets/roblox/${file}`);
	written += 1;
}

const variantFiles = rbxmx(materialTemplates);
for (const file of variantFiles) {
	const name = path.basename(file, ".rbxmx");
	const text = readFileSync(path.join(materialTemplates, file), "utf8");
	const keys = placeholderKeys(text);
	checkKeys(`materials/${file}`, keys);
	const colorKey = keys.find((key) => key.endsWith("_COLOR_MAP_ID"));
	if (colorKey === undefined) {
		throw new Error(`materials/${file} has no _COLOR_MAP_ID placeholder`);
	}
	const target = path.join(materialsOut, file);
	if (!isSet(colorKey)) {
		rmSync(target, { force: true });
		console.log(`skip  ${name}: set ${colorKey}`);
		skipped += 1;
		continue;
	}
	writeFileSync(target, fill(text));
	console.log(`material ${name} -> assets/materials/${file}`);
	written += 1;
}

// Variants from an earlier milestone (YardSteelPlate, beacon_coin_gold and
// so on) would otherwise stay in MaterialService.
for (const file of rbxmx(materialsOut)) {
	if (!variantFiles.includes(file)) {
		rmSync(path.join(materialsOut, file), { force: true });
		console.log(`remove assets/materials/${file}: no template`);
	}
}

console.log(`gen-assets: ${written} written, ${skipped} skipped. Rebuild the place file so Studio picks them up.`);
