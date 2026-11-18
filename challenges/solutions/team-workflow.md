# Team workflow, level 3: who must review

Starts from `m06-drone-wrench`.

The check is `challenges/team-workflow.luau`. It is not part of the default suite. You edit `challenges/work/code_owners.luau`. It needs no Git and no GitHub: it checks the matching rule that a CODEOWNERS file applies, which is the part people get wrong.

```lua
require(game.ReplicatedStorage.GameTests.challenges["team-workflow"]).run(nil)
```

- `owners_star`, `owners_extension`: `*` matches every file and `*.md` matches that extension at any depth.
- `owners_folder_beats_star`, `owners_last_rule_wins`, `owners_later_folder_beats_md`: the LAST matching rule wins, not the most specific one. Order the file from general to specific.
- `owners_folder_needs_slash`: `/src/server/` must not match `src/serverless/`.
- `owners_dot_folder`: a folder pattern also works for a folder that starts with a dot.
- `owners_no_match`: no rule means no owner, an empty list.
- `reviewers_union`: the people to ask for a whole change, each once and sorted.

The stock file returns the first rule whose pattern equals the path, and `{ "@everyone" }` otherwise. It fails every check, so a pass means you wrote the matching.

## Sketch

`work/code_owners.luau`

```lua
export type Rule = {
	pattern: string,
	owners: { string },
}

local CodeOwners = {}

local function matches(pattern: string, path: string): boolean
	if pattern == "*" then
		return true
	end
	if string.sub(pattern, 1, 2) == "*." then
		local extension = string.sub(pattern, 2)
		return string.sub(path, -#extension) == extension
	end
	if string.sub(pattern, 1, 1) == "/" then
		local body = string.sub(pattern, 2)
		if string.sub(body, -1) == "/" then
			return string.sub(path, 1, #body) == body
		end
		return path == body
	end
	return false
end

function CodeOwners.owners(rules: { Rule }, path: string): { string }
	local found: { string } = {}
	for _, rule in rules do
		if matches(rule.pattern, path) then
			found = rule.owners
		end
	end
	return found
end

function CodeOwners.reviewers(rules: { Rule }, paths: { string }): { string }
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	for _, path in paths do
		for _, owner in CodeOwners.owners(rules, path) do
			if not seen[owner] then
				seen[owner] = true
				table.insert(list, owner)
			end
		end
	end
	table.sort(list)
	return list
end

return CodeOwners
```

On GitHub the same rules sit in `.github/CODEOWNERS`. With branch protection set to require review from code owners, a pull request cannot merge until the owners of every changed file have approved.
