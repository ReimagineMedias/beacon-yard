#!/usr/bin/env bash
# Checks every milestone tag the way CI checks main. Each tag is checked
# out into a temporary git worktree, then this runs wally install (for a
# tag that has a wally.lock), stylua --check, selene, the id guard and rojo
# build there. The id guard used is the one in your
# current checkout, so old tags are held to today's rule.
#
# Usage: scripts/check-milestones.sh [tag-pattern]
#   tag-pattern defaults to m[0-9][0-9]-*
#   KEEP_BUILDS=dir  copies each built place to dir/<tag>.rbxlx
#
# Needs git, node and the Rokit tools (rojo, stylua, selene, wally) on PATH.

set -uo pipefail

pattern="${1:-m[0-9][0-9]-*}"
repo="$(git rev-parse --show-toplevel)"
guard="$repo/scripts/check-ids.mjs"
work="$(mktemp -d)"

cleanup() {
	git -C "$repo" worktree prune >/dev/null 2>&1 || true
	rm -rf "$work"
}
trap cleanup EXIT

mapfile -t tags < <(git -C "$repo" tag --list "$pattern" --sort=refname)
if [ "${#tags[@]}" -eq 0 ]; then
	echo "No tags match $pattern, nothing to check"
	exit 0
fi

failed=0
for tag in "${tags[@]}"; do
	dir="$work/$tag"
	git -C "$repo" worktree add --detach --quiet "$dir" "$tag"
	log="$work/$tag.log"
	(
		set -e
		cd "$dir"
		if [ -f wally.lock ]; then
			wally install >/dev/null 2>&1
			echo "wally install: ok"
		fi
		stylua --check .
		echo "stylua: ok"
		selene src tests | tail -n 3 | tr '\n' ' ' | sed 's/^/selene: /'
		echo
		node "$guard" "$dir"
		rojo build default.project.json -o "$work/$tag.rbxlx" >/dev/null
		echo "rojo build: ok"
	) >"$log" 2>&1
	status=$?
	if [ "$status" -eq 0 ]; then
		echo "PASS $tag"
	else
		echo "FAIL $tag"
		failed=1
	fi
	sed 's/^/    /' "$log"
	if [ -n "${KEEP_BUILDS:-}" ] && [ -f "$work/$tag.rbxlx" ]; then
		mkdir -p "$KEEP_BUILDS"
		cp "$work/$tag.rbxlx" "$KEEP_BUILDS/$tag.rbxlx"
	fi
	git -C "$repo" worktree remove --force "$dir"
done

if [ "$failed" -ne 0 ]; then
	echo "check-milestones: at least one tag failed"
	exit 1
fi
echo "check-milestones: ${#tags[@]} tag(s) passed"
