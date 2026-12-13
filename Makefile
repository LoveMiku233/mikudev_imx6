# mikudev — i.MX6ULL
export ARCH := arm
# Keep the kernel release stable even when shallow clones omit version tags.
export LOCALVERSION :=
TOOLCHAIN ?= /opt/arm-gnu-toolchain
export CROSS_COMPILE := $(TOOLCHAIN)/bin/arm-none-linux-gnueabihf-
export PATH := $(TOOLCHAIN)/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
JOBS ?= 12
OUT := $(CURDIR)/out
K := $(MAKE) -C third_party/linux_mainline O=$(OUT)/linux
U := $(MAKE) -C out/uboot-source O=$(OUT)/uboot
B := $(MAKE) -C third_party/buildroot O=$(OUT)/buildroot
export BR2_DL_DIR := $(OUT)/dl
.DEFAULT_GOAL := img
.NOTPARALLEL:
.PHONY: sources linux dts uboot rootfs img usb module

SUBMODULES := linux_mainline uboot-mainline buildroot wireless-regdb
SUBMODULE_GIT := $(addprefix third_party/,$(addsuffix /.git,$(SUBMODULES)))

.PHONY: regdb
sources:
	git submodule sync --recursive
	git submodule update --init --recursive --depth 1
	cd third_party/wireless-regdb && sha256sum -c ../../configs/regdb.sha256

$(SUBMODULE_GIT):
	git submodule update --init --depth 1 -- $(@D)

regdb: third_party/wireless-regdb/.git
	cd third_party/wireless-regdb && sha256sum -c ../../configs/regdb.sha256

out/linux/.config: configs/linux.config | third_party/linux_mainline/.git
	mkdir -p out/linux
	$(K) KCONFIG_ALLCONFIG=$(CURDIR)/$< alldefconfig

linux: out/linux/.config regdb
	$(K) -j$(JOBS) zImage modules
	cp out/linux/arch/arm/boot/zImage out/

dts: out/linux/.config
	$(K) -j$(JOBS) dtbs_prepare
	bash scripts/dts.sh

.PHONY: prepare-uboot
prepare-uboot: third_party/uboot-mainline/.git
	bash scripts/prepare-uboot.sh

out/uboot/.config: board/uboot/uboot.patch | prepare-uboot
	$(U) mx6ull_aes_emmc_defconfig

uboot: out/uboot/.config
	$(U) -j$(JOBS) all
	cp out/uboot/u-boot-dtb.imx out/
	cp board/usb/*.lst out/

out/buildroot/.config: configs/buildroot.config | third_party/buildroot/.git
	mkdir -p out
	sed 's|@TOOLCHAIN@|$(TOOLCHAIN)|g' $< > out/buildroot.defconfig
	$(B) BR2_DEFCONFIG=$(OUT)/buildroot.defconfig defconfig

rootfs: out/buildroot/.config
	$(B) -j$(JOBS)

img: linux dts uboot rootfs
	bash scripts/image.sh

module: linux
	test -n "$(DRIVER)" && test -f "$(DRIVER)/Makefile"
	$(K) M=$(abspath $(DRIVER)) modules
	python3 scripts/compdb.py $(APP_FLAGS)

usb: uboot
	cd out && uuu imx6ull-aes-ums.lst

.PHONY: app clangd
APP ?= apps/01_hello
APP_FLAGS := -std=gnu11 -Wall -Wextra -O2 -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard
app:
	mkdir -p out/apps
	$(CROSS_COMPILE)gcc $(APP_FLAGS) $(APP)/*.c -o out/apps/$(notdir $(APP))

clangd: linux
	python3 scripts/compdb.py $(APP_FLAGS)
