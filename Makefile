# mikudev — i.MX6ULL
export ARCH := arm
export CROSS_COMPILE := /opt/arm-gnu-toolchain/bin/arm-none-linux-gnueabihf-
export PATH := /opt/arm-gnu-toolchain/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
JOBS ?= 12
OUT := $(CURDIR)/out
K := $(MAKE) -C src/linux O=$(OUT)/linux
U := $(MAKE) -C src/uboot-mainline O=$(OUT)/uboot
B := $(MAKE) -C src/buildroot O=$(OUT)/buildroot
DT := nxp/imx/imx6ull-aes.dtb
.DEFAULT_GOAL := img
.NOTPARALLEL:
.PHONY: sources linux dts uboot rootfs img usb module

sources: src/linux/Makefile src/uboot-mainline/Makefile src/buildroot/Makefile

src/linux/Makefile:
	bash fetch.sh linux https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git v7.2.9 5fce161649b4d779d1b76d9fcd52dc77779774b8
src/uboot-mainline/Makefile:
	bash fetch.sh uboot-mainline https://github.com/u-boot/u-boot.git v2026.10 5508406582f6f7120dce0c4b3059819a41788db2
src/buildroot/Makefile:
	bash fetch.sh buildroot https://github.com/buildroot/buildroot.git 2026.02 52ee2f5644da5389634b2465f1dc31deb5a4807c

out/linux/.config: board/linux.config | src/linux/Makefile
	mkdir -p out/linux
	$(K) KCONFIG_ALLCONFIG=$(CURDIR)/$< alldefconfig

linux: out/linux/.config
	$(K) -j$(JOBS) zImage modules
	cp out/linux/arch/arm/boot/zImage out/

dts: out/linux/.config
	cp board/imx6ull-aes.dts* src/linux/arch/arm/boot/dts/nxp/imx/
	$(K) -j$(JOBS) $(DT)
	cp out/linux/arch/arm/boot/dts/$(DT) out/

out/uboot/.config: board/uboot.patch | src/uboot-mainline/Makefile
	cd src/uboot-mainline && (patch -p1 -R -f --dry-run < ../../$< >/dev/null || patch -p1 -f < ../../$<)
	$(U) mx6ull_aes_emmc_defconfig

uboot: out/uboot/.config
	$(U) -j$(JOBS) all
	cp out/uboot/u-boot-dtb.imx out/
	cp board/*.lst out/

out/buildroot/.config: board/buildroot.config | src/buildroot/Makefile
	$(B) BR2_DEFCONFIG=$(CURDIR)/$< defconfig

rootfs: out/buildroot/.config
	$(B) -j$(JOBS)

img: linux dts uboot rootfs
	bash image.sh

module: linux
	test -n "$(DRIVER)" && test -f "$(DRIVER)/Makefile"
	$(K) M=$(abspath $(DRIVER)) modules

usb: uboot
	cd out && uuu imx6ull-aes-ums.lst
