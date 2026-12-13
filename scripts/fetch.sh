#!/bin/bash
set -euo pipefail
# Export only the pinned source tree. Keep build output and Git history separate.
mkdir -p third_party
tmp=$(mktemp -d third_party/.fetch.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp/repo"
if [[ $3 == HEAD ]]; then
    # The small regulatory database has no release tag at the pinned revision.
    git -C "$tmp/repo" fetch --no-tags "$2" HEAD
    git -C "$tmp/repo" merge-base --is-ancestor "$4" FETCH_HEAD
else
    git -C "$tmp/repo" fetch --depth=1 "$2" "refs/tags/$3"
    test "$(git -C "$tmp/repo" rev-parse FETCH_HEAD^{commit})" = "$4"
fi
mkdir "$tmp/tree"
git -C "$tmp/repo" archive "$4" | tar -x -C "$tmp/tree"
mv -T "$tmp/tree" "third_party/$1"
