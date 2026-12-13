#!/usr/bin/env bash
# Run as a normal user. Only package and toolchain installation use sudo.
set -uo pipefail
cd -- "$(dirname -- "$0")" || exit 1
export PATH="/opt/arm-gnu-toolchain/bin:/usr/sbin:/sbin:$PATH"
arm=/opt/arm-gnu-toolchain
cc=$arm/bin/arm-none-linux-gnueabihf-gcc
archive=arm-gnu-toolchain-15.2.rel1-x86_64-arm-none-linux-gnueabihf.tar.xz
packages=(build-essential git bc bison flex libssl-dev libncurses-dev
 python3 python3-setuptools python3-pyelftools swig device-tree-compiler
 libgnutls28-dev rsync cpio unzip wget file patch gzip bzip2 xz-utils perl
 fakeroot kmod fdisk e2fsprogs gawk make tar ca-certificates)
missing_packages() {
    missing=()
    local pkg
    for pkg in "${packages[@]}"; do
        dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "ok installed" || missing+=("$pkg")
    done
}

compiler_ok() {
    [[ -x $cc && $("$cc" -dumpfullversion) == 15.2.* ]] &&
        echo 'int main(void){return 0;}' | "$cc" -x c - -o /dev/null
}

check_env() {
    local rc=0 part
    echo "系统 $(uname -sm)  CPU $(nproc) 核  项目 $PWD"
    df -h . | tail -1
    missing_packages
    if (( ${#missing[@]} )); then
        echo "缺少构建软件包：${missing[*]}"
        rc=1
    else
        echo "[通过] Ubuntu 编译依赖"
    fi
    if compiler_ok; then
        echo "[通过] $("$cc" -dumpmachine) GCC $("$cc" -dumpfullversion) 编译链接"
    else
        echo "[缺失或异常] $cc"
        rc=1
    fi
    for part in linux_mainline uboot-mainline buildroot; do
        if [[ -s third_party/$part/Makefile ]]; then
            echo "[已就绪] third_party/$part"
        else
            echo "[待下载] $part，执行 make sources"
        fi
    done
    for part in libelf-dev python3-dev; do
        dpkg-query -W -f='${Status}' "$part" 2>/dev/null | grep -q "ok installed" || echo "[可选] $part（当前配置可跳过）"
    done
    command -v uuu >/dev/null && echo "[已安装] UUU" || echo "[可选] USB 下载需安装 uuu"
    return "$rc"
}

confirm() {
    local answer
    read -rp "$1 [y/N] " answer && [[ $answer == y || $answer == Y ]]
}

install_env() (
    set -e
    missing_packages
    command -v uuu >/dev/null || missing+=(uuu)
    command -v lsusb >/dev/null || missing+=(usbutils)
    if (( ${#missing[@]} )); then
        echo "待安装：${missing[*]}"
        confirm '使用 sudo apt-get 安装以上软件包？' || exit 0
        sudo apt-get update
        sudo apt-get install -y "${missing[@]}"
    fi
    if ! compiler_ok; then
        if [[ -e $arm || -L $arm ]]; then
            echo "$arm 已存在但检测失败，保留原目录，请检查编译器。"
            exit 1
        fi
        file=$HOME/arm-dev/$archive
        if [[ ! -f $file ]]; then
            echo "请准备 Arm GNU 15.2.Rel1 官方压缩包 $archive"
            read -rp '本地压缩包绝对路径：' file
        fi
        [[ -f $file ]] || { echo '压缩包不存在'; exit 1; }
        confirm "确认压缩包来源可信并安装到 $arm？" || exit 0
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        tar -xJf "$file" --strip-components=1 -C "$tmp"
        test -x "$tmp/bin/arm-none-linux-gnueabihf-gcc"
        sudo mkdir "$arm"
        sudo cp -a --no-preserve=ownership "$tmp/." "$arm/"
        compiler_ok
    fi
    echo '安装完成，重新检查环境。'
    check_env
)

verify_image() (
    set -e
    cd out
    sha256sum -c mikudev.img.sha256
    sfdisk --verify mikudev.img
    tmp=$(mktemp -d .verify.XXXXXX)
    trap 'rm -rf "$tmp"' EXIT
    dd if=mikudev.img of="$tmp/boot" bs=1M skip=16 count=64 status=none
    dd if=mikudev.img of="$tmp/root" bs=1M skip=80 count=128 status=none
    e2fsck -fn "$tmp/boot"
    e2fsck -fn "$tmp/root"
    cmp -n "$(stat -c %s u-boot-dtb.imx)" -i 0:1024 u-boot-dtb.imx mikudev.img
    for f in zImage imx6ull-aes.dtb; do
        debugfs -R "dump /$f $tmp/$f" "$tmp/boot"
        cmp "$f" "$tmp/$f"
    done
    debugfs -R 'stat /sbin/init' "$tmp/root" | grep 'Inode:'
    echo '镜像、分区和启动文件检查通过。'
)

usb_detect() {
    if ! command -v uuu >/dev/null; then
        echo '缺少 uuu，请使用菜单 2 安装。'
        command -v lsusb >/dev/null && lsusb
        return 1
    fi
    echo '请切换至 USB SDP 模式并连接 OTG。WSL 需先接入 USB 设备。'
    uuu -lsusb
}

usb_download() (
    set -e
    usb_detect
    echo '将 AES U-Boot 加载到 RAM，可能将 eMMC 映射为 USB 磁盘。不会写入 IMG。'
    confirm '已核对板型、DDR 和 USB 设备，继续下载？' || exit 0
    make usb
    echo '请检查串口及 USB 磁盘。整盘写入步骤见 README.md。'
)

run_task() {
    local driver
    case "$1" in
        1|check) check_env ;;
        2|install) install_env ;;
        3|sources) make sources ;;
        4|linux) make linux ;;
        5|dts) make dts ;;
        6|uboot) make uboot ;;
        7|rootfs) make rootfs ;;
        8|img) make img && verify_image ;;
        9|verify) verify_image ;;
        10|detect) usb_detect ;;
        11|usb) usb_download ;;
        12|module)
            driver=${2:-}
            if [[ -z $driver ]]; then
                read -rp '驱动目录（例如 drivers/01_hello）：' driver || return 1
            fi
            [[ -f $driver/Makefile && $driver =~ ^drivers/[a-zA-Z0-9_./-]+$ && $driver != *..* ]] ||
                { echo '请选择 drivers 下含 Makefile 的目录。'; return 1; }
            make module DRIVER="$driver" ;;
        *) echo '无效选项。'; return 2 ;;
    esac
}

if (( $# )); then
    run_task "$@"
    exit $?
fi
while true; do
    cat <<'MENU'

  mikudev  /  i.MX6ULL
  ───────────────────────────────────────────
   1  环境检测           2  安装缺失依赖与工具链
   3  获取上游源码       4  Linux 内核与模块
   5  设备树 DTB         6  U-Boot
   7  Buildroot          8  完整编译并校验 IMG
   9  校验已有镜像      10  检测 USB 设备
  11  UUU 下载到 RAM    12  编译自己的驱动
   0  退出
MENU
    read -rp '选择 > ' choice || break
    [[ $choice == 0 ]] && break
    run_task "$choice"
    rc=$?
    if (( rc )); then echo "操作未通过（$rc），请查看上面的提示。"; fi
done
