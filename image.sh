#!/bin/bash
set -euo pipefail
# Assemble an ordinary file only. U-Boot at 1 KiB, ext4 at 16 and 80 MiB.
tmp=$(mktemp -d "$PWD/out/.img.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/boot" "$tmp/root"
cp out/zImage out/imx6ull-aes.dtb "$tmp/boot/"
test "$(stat -c %s out/u-boot-dtb.imx)" -le $((16*1024*1024-1024))
mkfs.ext4 -q -F -L BOOT -O ^64bit,^metadata_csum -d "$tmp/boot" "$tmp/boot.ext4" 64M
make -s -C third_party/linux_mainline O="$PWD/out/linux" INSTALL_MOD_PATH="$tmp/mod" INSTALL_MOD_STRIP=1 modules_install
# Preserve ownership and modes from Buildroot, including the serial login files.
fakeroot -- bash -e -s "$tmp" <<'ROOT'
t=$1
tar -xpf out/buildroot/images/rootfs.tar -C "$t/root"
cp -r "$t/mod/lib/modules" "$t/root/lib/"
unlink "$t/root/lib/modules/$(cat out/linux/include/config/kernel.release)/build"
chown -R 0:0 "$t/root/lib/modules"
echo ttymxc0 >> "$t/root/etc/securetty"
test -e "$t/root/sbin/init"
mkfs.ext4 -q -F -L ROOTFS -d "$t/root" "$t/root.ext4" 128M
ROOT
img=$tmp/mikudev.img
truncate -s 216M "$img"
sfdisk -q "$img" <<'MBR'
label: dos
start=32768, size=131072, type=83, bootable
start=163840, size=262144, type=83
MBR
dd if=out/u-boot-dtb.imx of="$img" bs=1K seek=1 conv=notrunc status=none
dd if="$tmp/boot.ext4" of="$img" bs=1M seek=16 conv=notrunc status=none
dd if="$tmp/root.ext4" of="$img" bs=1M seek=80 conv=notrunc status=none
mv "$img" out/mikudev.img
cd out
sha256sum mikudev.img | tee mikudev.img.sha256
