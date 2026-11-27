#!/usr/bin/env bash
# Type-checks src/ and tests/ with luau-lsp, the same checker Studio's
# script editor and VS Code use. selene lints style and mistakes; this
# reads every `--!strict` file and fails on a wrong type, a missing field,
# or a call that cannot work.
#
# It needs a sourcemap, so the checker knows what game.ReplicatedStorage.X
# is, and Roblox's global type definitions, which this downloads once into
# .luau-types/ (git-ignored) at the same version as the luau-lsp pinned in
# rokit.toml. Run `wally install` first, so the packages are in the map.
#
# The Jest specs in unit/ are checked against a second sourcemap, the one
# test.project.json makes, because they need the Jest dev packages, and
# the plugin against a third, from plugin.project.json.
#
# Usage: scripts/typecheck.sh
#   LUAU_LSP=/path/to/luau-lsp  to use a binary that is not on PATH
#
# Only main is held to this. The older milestone tags were written before
# the check existed and several of them fail it.

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

lsp="${LUAU_LSP:-luau-lsp}"
version="$(sed -n 's|^luau-lsp = "JohnnyMorganz/luau-lsp@\(.*\)"|\1|p' rokit.toml)"
if [ -z "$version" ]; then
	echo "typecheck: rokit.toml does not pin luau-lsp" >&2
	exit 1
fi

types=".luau-types/globalTypes-$version.d.luau"
if [ ! -f "$types" ]; then
	mkdir -p .luau-types
	curl -fsSL "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$version/scripts/globalTypes.d.luau" -o "$types"
fi

rojo sourcemap default.project.json -o sourcemap.json

"$lsp" analyze \
	--sourcemap sourcemap.json \
	--definitions="$types" \
	--base-luaurc .luaurc \
	src tests

rojo sourcemap test.project.json -o sourcemap.json

"$lsp" analyze \
	--sourcemap sourcemap.json \
	--definitions="$types" \
	--base-luaurc .luaurc \
	unit tasks

# The Yard Zone plugin (m15) has its own tree: plugin.project.json.
rojo sourcemap plugin.project.json -o sourcemap.json

"$lsp" analyze 	--sourcemap sourcemap.json 	--definitions="$types" 	--base-luaurc .luaurc 	plugins

echo "typecheck: src, tests, unit, tasks and plugins are clean"
