#!/usr/bin/env bash
# Keep patches in a generated tree. Do not modify the U-Boot submodule.
set -euo pipefail
src=third_party/uboot-mainline
patchfile=board/uboot/uboot.patch
rev=$(git -C "$src" rev-parse HEAD)
key="$rev-$(git hash-object "$patchfile")"
dest="out/uboot-src/$key"
if [[ ! -f $dest/Makefile ]]; then
    mkdir -p out/uboot-src
    tmp=$(mktemp -d out/uboot-src/.prepare.XXXXXX)
    trap 'rm -rf "$tmp"' EXIT
    git -C "$src" archive "$rev" | tar -x -C "$tmp"
    patch -s -d "$tmp" -p1 -f < "$patchfile"
    mv -T "$tmp" "$dest"
fi
ln -sfnT "uboot-src/$key" out/uboot-source
