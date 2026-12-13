#!/bin/bash
set -euo pipefail
# Export only the pinned source tree. Keep build output and Git history separate.
mkdir -p src
tmp=$(mktemp -d src/.fetch.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp/repo"
git -C "$tmp/repo" fetch --depth=1 "$2" "refs/tags/$3"
test "$(git -C "$tmp/repo" rev-parse FETCH_HEAD^{commit})" = "$4"
mkdir "$tmp/tree"
git -C "$tmp/repo" archive FETCH_HEAD | tar -x -C "$tmp/tree"
mv -T "$tmp/tree" "src/$1"
