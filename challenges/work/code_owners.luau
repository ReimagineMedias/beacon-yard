--!strict

-- Starts from m06-drone-wrench.
-- Learner file. Team workflow: who must review a change. A rule is a path
-- pattern and its owners, the way a GitHub CODEOWNERS file lists them. Paths
-- have no leading slash ("src/server/CoinService.luau").
-- Patterns: "*" matches every file. "*.ext" matches any file with that
-- extension, at any depth. A pattern that starts and ends with "/" matches
-- everything under that folder from the repository root ("/src/server/").
-- A pattern that starts with "/" and does not end with "/" matches that one
-- file ("/default.project.json").
-- owners returns the owners of the LAST rule that matches the path, and an
-- empty list when no rule matches. reviewers returns every owner of every
-- changed path, once each, sorted alphabetically.
-- Do not edit team-workflow.luau.

export type Rule = {
	pattern: string,
	owners: { string },
}

local CodeOwners = {}

function CodeOwners.owners(rules: { Rule }, path: string): { string }
	for _, rule in rules do
		if rule.pattern == path then
			return rule.owners
		end
	end
	return { "@everyone" }
end

function CodeOwners.reviewers(_rules: { Rule }, _paths: { string }): { string }
	return {}
end

return CodeOwners
