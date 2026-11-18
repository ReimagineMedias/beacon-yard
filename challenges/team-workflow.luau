--!strict

-- Starts from m06-drone-wrench.
-- Level 3 check for team workflow: who must review a change. It reads only
-- work/code_owners.luau, a CODEOWNERS-style rule matcher. The rules are made
-- up for the test; they are not Beacon Yard's real owners.
-- Not part of the default suite.

type Rule = {
	pattern: string,
	owners: { string },
}

local CodeOwners = require(script.Parent:WaitForChild("work"):WaitForChild("code_owners")) :: {
	owners: (rules: { Rule }, path: string) -> { string },
	reviewers: (rules: { Rule }, paths: { string }) -> { string },
}

type ChallengeCtx = {
	expect: ((name: string, ok: boolean, reason: string) -> ())?,
}

local function expect(ctx: ChallengeCtx?, name: string, ok: boolean, reason: string)
	if ctx ~= nil and ctx.expect ~= nil then
		ctx.expect(name, ok, reason)
		return
	end
	if ok then
		print("TEST PASS " .. name)
	else
		print("TEST FAIL " .. name .. ": " .. reason)
	end
end

local function same(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

local function show(list: { string }): string
	return "{" .. table.concat(list, ", ") .. "}"
end

local function ownersOf(rules: { Rule }, path: string): { string }?
	local ok, result = pcall(CodeOwners.owners, rules, path)
	if ok then
		return result
	end
	return nil
end

local function run(ctx: ChallengeCtx?)
	local rules: { Rule } = {
		{ pattern = "*", owners = { "@team-leads" } },
		{ pattern = "*.md", owners = { "@docs" } },
		{ pattern = "/src/server/", owners = { "@gameplay" } },
		{ pattern = "/src/server/DataService.luau", owners = { "@data", "@gameplay" } },
		{ pattern = "/.github/", owners = { "@release" } },
	}

	local star = ownersOf(rules, "stylua.toml")
	expect(
		ctx,
		"owners_star",
		star ~= nil and same(star, { "@team-leads" }),
		"only the * rule matches stylua.toml, so the owner is @team-leads"
	)

	local ext = ownersOf(rules, "docs/guide/setup.md")
	expect(
		ctx,
		"owners_extension",
		ext ~= nil and same(ext, { "@docs" }),
		"*.md matches at any depth and comes after *, so the owner is @docs"
	)

	local folder = ownersOf(rules, "src/server/CoinService.luau")
	expect(
		ctx,
		"owners_folder_beats_star",
		folder ~= nil and same(folder, { "@gameplay" }),
		"/src/server/ matches and is later than *, so the owner is @gameplay"
	)

	local exact = ownersOf(rules, "src/server/DataService.luau")
	expect(
		ctx,
		"owners_last_rule_wins",
		exact ~= nil and same(exact, { "@data", "@gameplay" }),
		"the exact-file rule is the last that matches, so it replaces the folder rule"
	)

	local note = ownersOf(rules, "src/server/NOTES.md")
	expect(
		ctx,
		"owners_later_folder_beats_md",
		note ~= nil and same(note, { "@gameplay" }),
		"*.md and /src/server/ both match; the folder rule is later, so @gameplay wins"
	)

	local lookalike = ownersOf(rules, "src/serverless/Thing.luau")
	expect(
		ctx,
		"owners_folder_needs_slash",
		lookalike ~= nil and same(lookalike, { "@team-leads" }),
		"/src/server/ must not match src/serverless/..., so only * applies"
	)

	local workflow = ownersOf(rules, ".github/workflows/ci.yml")
	expect(
		ctx,
		"owners_dot_folder",
		workflow ~= nil and same(workflow, { "@release" }),
		"/.github/ matches everything under .github, so the owner is @release"
	)

	local narrow: { Rule } = { { pattern = "/src/", owners = { "@a" } } }
	local none = ownersOf(narrow, "README.md")
	local hit = ownersOf(narrow, "src/x.luau")
	expect(
		ctx,
		"owners_no_match",
		none ~= nil and #none == 0 and hit ~= nil and same(hit, { "@a" }),
		"no matching rule gives an empty list; a matching rule gives its owners"
	)

	local ok, combined = pcall(CodeOwners.reviewers, rules, {
		"src/server/DataService.luau",
		"README.md",
		"src/server/CoinService.luau",
	})
	expect(
		ctx,
		"reviewers_union",
		ok and same(combined, { "@data", "@docs", "@gameplay" }),
		"expected {@data, @docs, @gameplay} (each once, sorted), got " .. (if ok then show(combined) else "an error")
	)

	print("TEST SUITE DONE")
end

return {
	name = "team-workflow",
	milestone = "m06-drone-wrench",
	run = run,
}
