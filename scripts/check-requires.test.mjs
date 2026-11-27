import assert from "node:assert/strict";
import test from "node:test";
import { cycles, graphOf } from "./check-requires.mjs";

test("finds a loop through three modules", () => {
	const graph = graphOf([
		["A", 'local B = require(script.Parent.B)'],
		["B", 'local C = require(script.Parent.C)'],
		["C", 'local A = require(script.Parent.A)'],
	]);
	assert.deepEqual(cycles(graph), [["A", "B", "C", "A"]]);
});

test("accepts a shared module required from two places", () => {
	const graph = graphOf([
		["A", 'require(script.Parent.C) require(Shared:WaitForChild("D"))'],
		["B", 'require(script.Parent.C)'],
		["C", ""],
		["D", ""],
	]);
	assert.deepEqual(cycles(graph), []);
});
