#!/usr/bin/env bash
# Match Kbuild's preprocessing and use the kernel's own device tree compiler.
set -euo pipefail
kernel=third_party/linux_mainline
imx=$kernel/arch/arm/boot/dts/nxp/imx
inc=$kernel/scripts/dtc/include-prefixes
gcc -E -nostdinc -I "$inc" -I "$imx" -undef -D__DTS__ -x assembler-with-cpp \
    board/dts/imx6ull-aes.dts -o out/imx6ull-aes.dts.tmp
out/linux/scripts/dtc/dtc -b 0 -i board/dts -i "$imx" -i "$inc" \
    -Wno-unique_unit_address -Wno-unit_address_vs_reg -Wno-avoid_unnecessary_addr_size \
    -Wno-alias_paths -Wno-interrupt_map -Wno-simple_bus_reg \
    -o out/imx6ull-aes.dtb out/imx6ull-aes.dts.tmp
