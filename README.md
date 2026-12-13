# MikuDev for i.MX6ULL

Build a Linux system for i.MX6ULL and develop kernel modules and user-space tests in the same tree. The default image uses Linux 7.2.9, U-Boot 2026.10, Buildroot 2026.02, BusyBox and devtmpfs.

**Board status:** The starting point is the imx-forge Alpha / AES board. The image has passed host-side checks. Boot on the 100ask i.MX6ULL PRO remains unverified. Check the board revision and DDR settings before trying a spare SD card. Keep the original eMMC intact.

## Clone the project

~~~bash
git clone --recurse-submodules --shallow-submodules https://github.com/LoveMiku233/mikudev_imx6.git
cd mikudev_imx6
~~~

For an existing Git clone, run `make sources` after pulling changes. GitHub source ZIP archives omit submodule contents. Use Git to clone the project.

**Migrating from the old source cache:** If third_party already contains exported source trees without .git files, move those four directories to a backup outside the checkout before updating submodules. Preserve local edits and rebuild with a fresh out directory. Do not move initialized submodules.

## Quick start

Run these commands in Bash from the repository root on x86-64 Ubuntu 22.04 or WSL 2. Use the Linux filesystem and a checkout path without spaces. Run builds as a regular user.

~~~bash
./mikudev.sh check
./mikudev.sh install
./mikudev.sh sources
./mikudev.sh img
~~~

The installer prompts before installing packages. If Arm GNU 15.2.Rel1 is missing, supply the trusted x86-64 Linux archive for the arm-none-linux-gnueabihf target. Place it in the repository root, set ARM_ARCHIVE to its path or enter the path when prompted. The default installation directory is /opt/arm-gnu-toolchain. For an existing installation elsewhere, export TOOLCHAIN before running the commands.

Run `./mikudev.sh` for the interactive menu. Set `NO_COLOR=1` for plain text.

| Menu | Command | Action |
| --- | --- | --- |
| 1, 2, 3 | `check`, `install`, `sources` | Check the environment, install dependencies or fetch sources |
| 4, 5, 6, 7 | `linux`, `dts`, `uboot`, `rootfs` | Build one component |
| 8, 9 | `img`, `verify` | Build and verify, or verify the existing image |
| 10, 11 | `detect`, `usb` | List USB devices or load U-Boot into RAM |
| 12, 13, 14 | `module`, `clangd`, `app` | Build a module, update the compilation database or build an application |
| 0 | | Exit |

## Manual build from a fresh checkout

The following steps reproduce the build without the menu. Run all blocks in the same Bash session. Skip the toolchain extraction if the compiler is already installed.

### 1. Install host packages

~~~bash
sudo apt-get update
sudo apt-get install -y build-essential git make bc bison flex libssl-dev libelf-dev \
  libncurses-dev python3 python3-dev python3-setuptools python3-pyelftools swig \
  device-tree-compiler libgnutls28-dev rsync cpio unzip wget file patch gzip \
  bzip2 xz-utils perl fakeroot kmod fdisk e2fsprogs gawk tar ca-certificates
# Optional USB tools
sudo apt-get install -y uuu usbutils
~~~

### 2. Set up the cross compiler

Download [Arm GNU Toolchain](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads) 15.2.Rel1 and verify the archive against the vendor checksum. The commands below expect the archive in the current directory unless ARM_ARCHIVE is set.

~~~bash
set -e
export TOOLCHAIN="${TOOLCHAIN:-/opt/arm-gnu-toolchain}"
archive="${ARM_ARCHIVE:-$PWD/arm-gnu-toolchain-15.2.rel1-x86_64-arm-none-linux-gnueabihf.tar.xz}"
if [ ! -d "$TOOLCHAIN" ]; then
    test -f "$archive"
    sudo mkdir -p "$TOOLCHAIN"
    sudo tar -xJf "$archive" --strip-components=1 --no-same-owner -C "$TOOLCHAIN"
fi
export ARCH=arm
export LOCALVERSION=""
export CROSS_COMPILE="$TOOLCHAIN/bin/arm-none-linux-gnueabihf-"
export PATH="$TOOLCHAIN/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export JOBS="${JOBS:-4}"
ROOT="$PWD"
OUT="$ROOT/out"
mkdir -p "$OUT"
"${CROSS_COMPILE}gcc" --version
"${CROSS_COMPILE}gcc" -dumpmachine
~~~

### 3. Initialize the pinned Git submodules

~~~bash
make sources
~~~

The parent repository records four exact commits under [third_party](third_party). [.gitmodules](.gitmodules) maps each path to an upstream repository. The equivalent Git commands are:

~~~bash
git submodule sync --recursive
git submodule update --init --recursive --depth 1
git submodule status
(cd third_party/wireless-regdb && sha256sum -c ../../configs/regdb.sha256)
~~~

Use the recorded revisions for reproducible builds. Keep board edits in board/ and system settings in configs/. The kernel embeds regulatory.db and regulatory.db.p7s from the sibling wireless-regdb checkout. Buildroot downloads packages into out/dl during step 6.

### 4. Build Linux, modules and the device tree

~~~bash
K="$ROOT/third_party/linux_mainline"
mkdir -p "$OUT/linux"
make -C "$K" O="$OUT/linux" KCONFIG_ALLCONFIG="$ROOT/configs/linux.config" alldefconfig
make -C "$K" O="$OUT/linux" -j"$JOBS" zImage modules
cp "$OUT/linux/arch/arm/boot/zImage" "$OUT/"
make -C "$K" O="$OUT/linux" -j"$JOBS" dtbs_prepare
bash scripts/dts.sh
~~~

The [DTS helper](scripts/dts.sh) preprocesses board/dts directly and runs the kernel-built device tree compiler. It leaves the Linux checkout unchanged.

### 5. Apply the board patch and build U-Boot

~~~bash
bash scripts/prepare-uboot.sh
U="$OUT/uboot-source"
make -C "$U" O="$OUT/uboot" mx6ull_aes_emmc_defconfig
make -C "$U" O="$OUT/uboot" -j"$JOBS" all
cp "$OUT/uboot/u-boot-dtb.imx" "$OUT/"
cp board/usb/*.lst "$OUT/"
~~~

The [U-Boot helper](scripts/prepare-uboot.sh) exports the checked-out commit to out/uboot-src, applies board/uboot/uboot.patch there, and points out/uboot-source to the prepared tree. Its cache key includes the commit and patch content.

### 6. Build the root filesystem

~~~bash
export BR2_DL_DIR="$OUT/dl"
B="$ROOT/third_party/buildroot"
sed "s|@TOOLCHAIN@|$TOOLCHAIN|g" configs/buildroot.config > "$OUT/buildroot.defconfig"
make -C "$B" O="$OUT/buildroot" BR2_DEFCONFIG="$OUT/buildroot.defconfig" defconfig
make -C "$B" O="$OUT/buildroot" -j"$JOBS"
test -s "$OUT/buildroot/images/rootfs.tar"
~~~

### 7. Assemble and verify the image

~~~bash
bash scripts/image.sh
(cd out && sha256sum -c mikudev.img.sha256 && sfdisk -l mikudev.img)
./mikudev.sh verify
~~~

The [image script](scripts/image.sh) installs stripped kernel modules, extracts the Buildroot tarball under fakeroot and creates a 216 MiB MBR disk image. It writes only to a regular file. Verification checks the checksum, partition table, both ext4 filesystems, boot files and root init entry.

| Offset | Contents |
| --- | --- |
| 1 KiB | U-Boot |
| 16 MiB | 64 MiB ext4 partition with zImage and imx6ull-aes.dtb |
| 80 MiB | 128 MiB ext4 root filesystem |

## Everyday builds

~~~bash
make sources
make linux JOBS=4
make dts
make uboot
make rootfs
make img
./mikudev.sh verify
~~~

Plain `make` builds the entire image. Running a component target alone leaves an existing image unchanged. After editing the DTS, you can replace just the DTB at the root of the boot partition. Keep its filename. When changing toolchains, moving the checkout or switching upstream revisions, move the previous out directory aside and rebuild. For Buildroot or BusyBox configuration changes, start with a fresh out/buildroot directory.

## Where to write code

| Task | Edit | Output |
| --- | --- | --- |
| Kernel module | drivers/01_hello/hello.c and its Makefile | drivers/01_hello/hello.ko |
| User-space test | apps/01_hello/main.c | out/apps/01_hello |
| Linux device tree | board/dts/imx6ull-aes.dts and .dtsi | out/imx6ull-aes.dtb |
| System settings | configs/ | out/mikudev.img |
| Bootloader and USB | board/uboot/ and board/usb/ | out/u-boot-dtb.imx and the UUU list |

Use one directory per exercise. A single-file module named hello.c needs `obj-m := hello.o` in its Makefile. Application builds link all C files in the selected directory. Exercise binaries are separate from the system image.

~~~bash
make module DRIVER=drivers/01_hello
make app APP=apps/01_hello
make clangd
code .
~~~

In VS Code, open the Linux checkout through WSL and install the recommended clangd extension on the WSL side. The workspace disables duplicate C/C++ IntelliSense. Run `make clangd` after adding source files. Module builds automatically refresh compile_commands.json using Kbuild commands. New drivers use provisional kernel flags until compiled. Restart the clangd language server if needed.

After implementing your module, copy the .ko and application to the board running the matching kernel. Run on the board as root:

~~~bash
uname -r
cat /proc/device-tree/model
insmod ./hello.ko
dmesg | tail
./01_hello
rmmod hello
~~~

## Boot and USB download

Use a 115200 8N1 serial console. The default U-Boot waits for commands. The development image allows root login with an empty password. Keep it on an isolated development network.
Back up the target first. Write out/mikudev.img to a spare SD card with a raw disk image writer. This overwrites the selected disk's partition table and data. Select SD boot and check the device mapping in U-Boot before starting Linux.

~~~text
mmc list
ext4ls mmc 0:1 /
run sdbootaes
~~~

The SD command expects /dev/mmcblk0p2. For eMMC, confirm that MMC 1 is the intended device. Connect USB OTG in SDP mode and attach the USB device to WSL. Run on the host:

~~~bash
./mikudev.sh detect
./mikudev.sh usb
~~~

The direct alternative is `make usb`. On Windows, put u-boot-dtb.imx and imx6ull-aes-ums.lst in the same folder and run `uuu.exe imx6ull-aes-ums.lst` there.

UUU loads U-Boot into RAM. If the mass storage device does not appear, check the serial console and run `run emmcums` after verifying the device number. Decline host formatting prompts. Use raw mode only after verifying the disk and backup. Eject safely, power off, select eMMC boot and run `run emmcbootaes`. The expected root partition is /dev/mmcblk1p2.

### Porting to the 100ask PRO

Compare the schematic with the vendor BSP's 100ask_imx6ull-14x14.dts. Keep the current kernel's SoC includes and port the board wiring using current bindings. Check U-Boot DDR initialization and UART first, then UART1, USDHC1 card detection and power, USDHC2 eight-bit eMMC and pin conflicts. The current USDHC1 node retains no-1-8-v. The first Ethernet PHY address is 0 in the older vendor tree and 2 in the AES tree. Check reset pins before enabling Ethernet.

## Origin and licensing

Based on [imx-forge at 6bddf1a](https://github.com/Awesome-Embedded-Learning-Studio/imx-forge/tree/6bddf1a17ecc8c6be542fdc0f61a1cc8274d90bd).

Original MikuDev code defaults to [MIT](LICENSE). The example kernel module offers a choice of [GPLv2](LICENSES/GPL-2.0.txt) or MIT. The board files and U-Boot patch retain their own license terms.

See [Licensing and third-party notices](THIRD_PARTY_NOTICES.md) for file-level details and the [imx-forge copyright notice](LICENSE.imx-forge).
