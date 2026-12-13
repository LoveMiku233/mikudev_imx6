# mikudev · i.MX6ULL 驱动学习环境

在 Ubuntu-22 的 ~/mikudev_imx6 下执行。当前基线为 imx-forge 的 Alpha / AES 板，尚未验证百问网 PRO 实板。先用备用 SD 卡试启动，保留原 eMMC。

## 代码写在哪里

| 开发内容 | 编辑位置 | 编译命令 |
| --- | --- | --- |
| 内核驱动 | `drivers/01_hello/hello.c` 和同目录 Makefile | `make module DRIVER=drivers/01_hello` |
| 用户态测试 | `apps/01_hello/main.c` | `make app APP=apps/01_hello` |
| Linux 设备树 | `board/dts/imx6ull-aes.dts` 和同名 .dtsi | `make dts` |
| 内核、根文件系统配置 | `configs/` | `make img` |

每个练习单独建一个目录。驱动目录下的 Makefile 写 `obj-m := hello.o`，文件名与 C 源文件对应。生成的 .ko 在驱动目录中。应用目录下的所有 .c 会一起链接，程序输出到 `out/apps/01_hello`。两个练习入口都只提供骨架，未自动装入镜像。

板级 U-Boot 补丁和 UUU 下载文件分别放在 board/uboot/ 和 board/usb/。scripts/ 存放构建辅助程序。third_party/ 是上游源码，out/ 是构建产物。

## VS Code 与 clangd

在 WSL 终端执行 `cd ~/mikudev_imx6`，然后运行 `code .` 或使用 VS Code 的 WSL 窗口打开这个目录。确认左下角连接 Ubuntu-22，扩展 clangd 安装在 WSL 端。按提示安装 clangd 语言服务器，也可以使用 Ubuntu 的 clangd 包。项目设置只在本工作区关闭微软 C/C++ 的重复智能提示。

首次构建或新增源码后运行 `make clangd`（菜单 13）。scripts/compdb.py 根据内核和外部模块的 .cmd 文件生成根目录 compile_commands.json，并为 apps/ 提供交叉编译参数。尚未编译的驱动暂借内核编译参数，菜单 12 编译成功后自动更新为模块实际参数。需要时在 VS Code 中执行 clangd: Restart language server。

## 交互菜单

```sh
cd ~/mikudev_imx6
./mikudev.sh
```

使用普通用户运行。首次使用按 1 检测环境，按 2 确认安装缺失的 Ubuntu 依赖和 UUU，再按 3 获取源码。交叉编译器已安装且能编译链接时跳过安装。缺失时从 ~/arm-dev/ 查找 arm-gnu-toolchain-15.2.rel1-x86_64-arm-none-linux-gnueabihf.tar.xz，也可输入可信的本地压缩包路径。已有异常的工具链目录不会被覆盖。

按 8 完整编译并检查镜像。按 9 单独校验 SHA-256、分区、文件系统、U-Boot、zImage 和 DTB 是否与 out/ 一致。若单独更新过内核或设备树，需要重新打包。按 10 查看 UUU 设备列表，11 经确认后仅下载到 RAM，12 编译 drivers/ 下的模块。13 更新补全数据库，14 编译应用。0 退出。设置 NO_COLOR=1 可关闭彩色输出。

也可以直接执行 `./mikudev.sh check`、`./mikudev.sh install`、`./mikudev.sh sources`、`./mikudev.sh img`、`./mikudev.sh verify`、`./mikudev.sh detect` 或 `./mikudev.sh usb`。

### 上游源码

third_party/sources.mk 记录仓库、标签和提交哈希。scripts/fetch.sh 对缺失的源码按标签浅拉取、核对提交后导出。Linux 放在 third_party/linux_mainline，U-Boot 在 third_party/uboot-mainline，Buildroot 在 third_party/buildroot。已有目录不会自动升级。换版本时先备份相应源码和 out/ 构建目录，再移开旧目录并更新清单。板级改动请保存在 board/ 下。


## 常用命令

```sh
make linux     # out/zImage 和内核模块
make dts       # out/imx6ull-aes.dtb
make img       # 含 U-Boot、内核、设备树、Buildroot 和模块的 out/mikudev.img
make sources   # 只获取三份上游源码，已存在的跳过
```

直接 make 等同于 make img。可加 JOBS=4 限制编译并发。单独执行 make dts 或 make linux 不会更新旧镜像。只改设备树时也可将新 DTB 替换到启动分区根目录，文件名保持不变。

- board/dts/ 保存 Linux DTS 和 DTSI。编辑这里的 DTS，make dts 会覆盖源码树里的同名副本。
- drivers/ 留给自己的代码。将生成的 hello.ko 传到运行对应内核的板子，执行 insmod、dmesg、rmmod。外部练习模块不自动装入镜像。
- third_party/ 下的源码和 out/ 产物不入库。重新克隆后首次编译需联网下载源码及 Buildroot 软件包。当前机器已用本地源码和下载缓存构建。需要 Arm GNU 15.2.Rel1 安装于 /opt/arm-gnu-toolchain，前缀 arm-none-linux-gnueabihf-。
- Ubuntu 主机依赖可用 `sudo apt install build-essential git bc bison flex libssl-dev libelf-dev libncurses-dev python3 python3-dev python3-setuptools python3-pyelftools swig device-tree-compiler libgnutls28-dev rsync cpio unzip wget file patch gzip bzip2 xz-utils perl fakeroot kmod fdisk e2fsprogs` 安装。改 Buildroot 或 BusyBox 配置后，先将 out/buildroot 移到别处再重建。

## 启动和下载

串口 115200 8N1。保留原 U-Boot 的手动启动方式。镜像采用 MBR，U-Boot 位于 1 KiB，两个 ext4 分区从 16 MiB、80 MiB 开始。主机名 mikudev，BusyBox 串口登录，默认 root 空密码，仅供隔离开发环境使用。

1. 确认核心板 DDR 参数、启动拨码和供电与板级配置兼容。备份目标介质，用整盘写入工具以 DD 模式将 out/mikudev.img 写入备用 SD 卡。写入会覆盖分区表和数据。
2. 从 SD 启动，在 U-Boot 中用 `mmc list` 和 `ext4ls mmc 0:1 /` 核对卡和文件。默认 `run sdbootaes` 使用 mmc 0 和 /dev/mmcblk0p2。成功后用 uname -r、cat /proc/device-tree/model 和 dmesg 核实。
3. 如需 eMMC，先确认设备号 1 是 eMMC。切到 USB SDP 下载模式并连接 OTG。安装 NXP UUU 并将 USB 设备接入 WSL 后运行 `make usb`。也可在 Windows 复制 out 中的 u-boot-dtb.imx 和 imx6ull-aes-ums.lst 到同一目录，在该目录执行 `uuu.exe imx6ull-aes-ums.lst`。
4. UUU 仅加载 U-Boot 到 RAM。若没有出现 USB 磁盘，检查串口，核对设备后可执行 `run emmcums`。不要接受系统格式化提示。确认目标磁盘和备份后再用 DD 模式写整盘镜像。弹出、断电、切回 eMMC 启动，执行 `run emmcbootaes`，默认根分区 /dev/mmcblk1p2。

## 百问网 PRO 适配顺序

本机旧 BSP 参考文件为 ~/imx6/sdk/imx-linux4.9.88-master/arch/arm/boot/dts/100ask_imx6ull-14x14.dts。对照 D 盘资料中的 04_开发板原理图，先确认板号。沿用新内核 imx6ull.dtsi 和当前板级文件结构，按新版绑定迁移接线。旧版整份 DTS 不宜直接覆盖。

先查 U-Boot DDR 初始化和串口，再查 Linux 的 UART1、USDHC1 卡检测与供电、USDHC2 八位 eMMC、引脚冲突。当前保留 USDHC1 的 no-1-8-v。暂时关闭未确认的外设，之后逐个启用。旧 BSP 的第一路 PHY 地址为 0，AES 为 2，复位脚也要核对。修改 Linux DTS 无法修复 U-Boot 早期 DDR 初始化。

## 许可证

mikudev 的原创部分采用 [MIT 许可证](LICENSE)。来自 imx-forge 的内容保留[上游许可证](LICENSE.imx-forge)，另有许可声明的文件遵循各自的许可条款。

## 来源

基于 https://github.com/Awesome-Embedded-Learning-Studio/imx-forge 提交 6bddf1a17ecc8c6be542fdc0f61a1cc8274d90bd，保留 LICENSE.imx-forge 和各文件许可。Linux 7.2.9、U-Boot 2026.10、Buildroot 2026.02 的提交固定在 third_party/sources.mk。精简根文件系统使用 BusyBox 和 devtmpfs，未额外打包原项目音频工具、无线和 SDMA 固件。
