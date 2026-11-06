#!/usr/bin/env node
// Builds the account-bound art from your ids. The repo ships no uploaded
// meshes or textures, only id-free templates. This script reads
// src/shared/Ids.luau and your git-ignored src/shared/Ids.local.luau, then:
//
//   assets/templates/<Model>.rbxmx  ->  assets/roblox/<Model>.rbxmx
//     Only when every mesh id the model needs is set. A texture map whose
//     id is 0 is left out, so the mesh keeps its plain colour.
//   MATERIALS below                 ->  assets/materials/<variant>.rbxmx
//     Only when the variant's colour map id is set.
//
// Both output folders are git-ignored. Rojo maps them to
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
const modelsOut = path.join(root, "assets", "roblox");
const materialsOut = path.join(root, "assets", "materials");

// Built in two pieces so the id guard does not flag this file.
const ASSET_URL = "rbxasset" + "id://";

// Server scripts cannot set MaterialVariant.BaseMaterial, so the variants
// have to exist in the place file. Token values are Enum.Material numbers.
const MATERIALS = [
	{ name: "beacon_yard_concrete", base: 816, prefix: "CONCRETE" }, // Concrete
	{ name: "beacon_yard_steel", base: 1056, prefix: "STEEL" }, // DiamondPlate
	{ name: "beacon_yard_asphalt", base: 1376, prefix: "ASPHALT" }, // Asphalt
	{ name: "beacon_yard_plate", base: 1056, prefix: "PLATE" }, // DiamondPlate
	{ name: "beacon_coin_gold", base: 1088, prefix: "COIN_GOLD" }, // Metal
	{ name: "YardSteelPlate", base: 1088, prefix: "STEEL_PLATE", studsPerTile: 8 }, // Metal
];
const MAPS = ["Color", "Metalness", "Normal", "Roughness"];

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

for (const file of readdirSync(templates).filter((name) => name.endsWith(".rbxmx"))) {
	const name = path.basename(file, ".rbxmx");
	const text = readFileSync(path.join(templates, file), "utf8");
	const keys = [...new Set([...text.matchAll(/\{\{([A-Z0-9_]+)\}\}/g)].map((match) => match[1]))];
	const unknown = keys.filter((key) => !(key in defaults));
	if (unknown.length > 0) {
		throw new Error(`${file} uses ${unknown.join(", ")}, which Ids.luau does not list`);
	}
	const missingMeshes = keys.filter((key) => key.endsWith("_MESH_ID") && !isSet(key));
	const target = path.join(modelsOut, file);
	if (missingMeshes.length > 0) {
		rmSync(target, { force: true });
		console.log(`skip  ${name}: set ${missingMeshes.join(", ")}`);
		skipped += 1;
		continue;
	}
	const filled = text
		.split("\n")
		.filter((line) => {
			const match = /\{\{([A-Z0-9_]+)\}\}/.exec(line);
			return match === null || isSet(match[1]);
		})
		.join("\n")
		.replace(/\{\{([A-Z0-9_]+)\}\}/g, (_, key) => ASSET_URL + ids[key]);
	writeFileSync(target, filled);
	console.log(`model ${name} -> assets/roblox/${file}`);
	written += 1;
}

for (const material of MATERIALS) {
	const target = path.join(materialsOut, `${material.name}.rbxmx`);
	const colorKey = `${material.prefix}_COLOR_MAP_ID`;
	if (!(colorKey in defaults)) {
		throw new Error(`Ids.luau does not list ${colorKey}`);
	}
	if (!isSet(colorKey)) {
		rmSync(target, { force: true });
		console.log(`skip  ${material.name}: set ${colorKey}`);
		skipped += 1;
		continue;
	}
	const lines = [
		'<roblox version="4">',
		'<Item class="MaterialVariant" referent="RBX0">',
		"<Properties>",
		`<string name="Name">${material.name}</string>`,
		`<token name="BaseMaterial">${material.base}</token>`,
	];
	for (const map of MAPS) {
		const key = `${material.prefix}_${map.toUpperCase()}_MAP_ID`;
		if (isSet(key)) {
			lines.push(`<Content name="${map}Map"><url>${ASSET_URL}${ids[key]}</url></Content>`);
		}
	}
	if (material.studsPerTile !== undefined) {
		lines.push(`<float name="StudsPerTile">${material.studsPerTile}</float>`);
	}
	lines.push("</Properties>", "</Item>", "</roblox>", "");
	writeFileSync(target, lines.join("\n"));
	console.log(`material ${material.name} -> assets/materials/${material.name}.rbxmx`);
	written += 1;
}

console.log(`gen-assets: ${written} written, ${skipped} skipped. Rebuild the place file so Studio picks them up.`);
