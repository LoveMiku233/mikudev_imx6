# mikudev — i.MX6ULL
export ARCH := arm
export CROSS_COMPILE := /opt/arm-gnu-toolchain/bin/arm-none-linux-gnueabihf-
export PATH := /opt/arm-gnu-toolchain/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
JOBS ?= 12
OUT := $(CURDIR)/out
K := $(MAKE) -C third_party/linux_mainline O=$(OUT)/linux
U := $(MAKE) -C third_party/uboot-mainline O=$(OUT)/uboot
B := $(MAKE) -C third_party/buildroot O=$(OUT)/buildroot
DT := nxp/imx/imx6ull-aes.dtb
.DEFAULT_GOAL := img
.NOTPARALLEL:
.PHONY: sources linux dts uboot rootfs img usb module

include third_party/sources.mk

out/linux/.config: board/linux.config | third_party/linux_mainline/Makefile
	mkdir -p out/linux
	$(K) KCONFIG_ALLCONFIG=$(CURDIR)/$< alldefconfig

linux: out/linux/.config
	$(K) -j$(JOBS) zImage modules
	cp out/linux/arch/arm/boot/zImage out/

dts: out/linux/.config
	cp board/imx6ull-aes.dts* third_party/linux_mainline/arch/arm/boot/dts/nxp/imx/
	$(K) -j$(JOBS) $(DT)
	cp out/linux/arch/arm/boot/dts/$(DT) out/

out/uboot/.config: board/uboot.patch | third_party/uboot-mainline/Makefile
	cd third_party/uboot-mainline && (patch -p1 -R -f --dry-run < ../../$< >/dev/null || patch -p1 -f < ../../$<)
	$(U) mx6ull_aes_emmc_defconfig

uboot: out/uboot/.config
	$(U) -j$(JOBS) all
	cp out/uboot/u-boot-dtb.imx out/
	cp board/*.lst out/

out/buildroot/.config: board/buildroot.config | third_party/buildroot/Makefile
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
