# Tang Nano 4K NES V3.1.56

**双击 [virtual_controller.pyw](tools/virtual_controller.pyw) 即可打开虚拟手柄，不弹出控制台。** 请把它和 [virtual_controller.py](tools/virtual_controller.py) 放在一起。原来的 `.py` 也可单独使用，启动后自动切换到无控制台模式。Windows 双击 `.py` 时可能先闪一下黑框。本次只更新 PC 工具，使用 V3.1.55 位流即可。

**V3.1.55 双击按住保持当前方向，三击才换向。** USB-C 在上时，左键控制左右，初始向左。右键控制上下，初始向上。左、右键短按为 A、B，单次按住 3 秒为 Start、Select。双击后一直按住只输出方向。两键一起按满 10 秒复位回菜单。

例如，菜单中快速按右键三次切到向下，接着每次双击按住右键都向下移动一项。再次三击切回向上。长按左键 3 秒启动。**同时按 A+B 打开删除提示，松开后单按并松开 A 永久删除，按 B 取消。** 见[按键说明](docs/flash_boot.md)和[验证记录](report/pad_gestures_v3.1.55.md)。

V3.1.52 源码改用共享 BDD 译码 6502 微码。与 V3.1.51 相比，微码从 145 降至 131 LUT，CPU 子树合计增加 13 LUT。整机布线后少 8 Logic、多 10 CLS，仍使用 10 块 BSRAM。实板已验证 Balloon、挖地雷、魂斗罗和 Mario 的启动与基本操作，见[微码设计与回归报告](report/microcode_bdd_v3.1.52.md)。已发布的 [V3.1.51 下载包](dist/V3.1.51/README.md)保持不变。

V3.1.51 保留 22 位 JTAG 字地址和 4 MiB HyperRAM 直通访问，简化了配置写入选择，JTAG 节省 8 LUT。见[综合与回归结果](report/jtag_meta_v3.1.51.md)。**必须使用新版 `nes_flash.py`，旧版下载工具的 CHR 和配置地址不兼容。** 已安装的游戏和默认目录无需改动。见[地址与验证记录](report/jtag_linear_v3.1.50.md)。

源码版支持 Mapper 0、**Mapper 2（UxROM）和 Mapper 1（MMC1 + CHR RAM）**。支持 32、64、128、256 KiB PRG，图案表仍使用片内 8 KiB RAM。使用本版位流并关闭虚拟手柄后，在本目录执行以下命令即可临时运行游戏。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py load .\roms\game.nes
~~~

要保存到外置 Flash，把 `load` 改为 `install`，工具会寻找 1、2、4 或 8 个连续空槽。旧版 Mapper 0 游戏可保留。详见[游戏格式、安装与限制](docs/flash_boot.md)和[仿真与资源报告](report/mapper_v3.1.49.md)。

## V3.1.51 完整包

[下载 V3.1.51 完整包](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.51/NES4K_V3.1.51.zip) · [游戏下载与手柄说明](dist/V3.1.51/README.md)

在解压目录运行 `py -3.12 .\nes_flash.py load game.nes` 临时试玩，或用 `py -3.12 .\nes_flash.py install game.nes` 安装到外置 Flash。请勿直接执行 `load_rom_user1.py`。完整包已包含 6502 服务程序 `service.bin`，无需自行汇编。

**以下按键仅适用于 V3.1.51 下载包。** 游戏中按 USB-C 左侧的板载按钮即可复位回菜单。当前游戏进度会丢失。见[按键验证记录](report/flash_boot_v3.1.48.md)。

安装游戏时可省略槽号，工具会自动查找第一个完全空白的游戏区。用 `py -3.12 -B tools/flash/nes_flash.py list` 查看已有游戏。菜单中用 ↑/↓ 选择、Enter 启动。按 X 请求删除，松开后按 Z 确认或 X 取消。V3.1.46 的 N4K1 游戏无需重装。见[使用说明](docs/flash_boot.md)与[实板报告](report/flash_boot_v3.1.47.md)。

## 历史交付 V3.1.40

主线沿用四通道 HDMI 音频和虚拟手柄。V3.1.40 保留 6502 微码与加减法优化，恢复 USER1 两级采样。布线后使用 2,815/4,608 Logic、1,672 FF、1,964 CLS 和 9/10 BSRAM。详见[主线验证记录](report/jtag_sampling_v3.1.40.md)。

[下载 V3.1.40 完整包](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.40/NES4K_V3.1.40.zip) · [交付件与使用说明](dist/V3.1.40/README.md)

历次构建、专项测试和资源优化结果见[验证报告索引](report/README.md)。

从本目录执行构建和专项回归。

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
powershell -ExecutionPolicy Bypass -File .\test.ps1
```

## V3.1.28 历史交付


在 Tang Nano 4K 上实现带声音的 NES 播放。专用 HyperRAM 控制器将整机布线 Logic 降至 **3142/4608**，相比 V3.1.27 减少 **17.08%**。支持 HDMI 画面、双 Pulse、Triangle 和 Noise 四通道音频及虚拟手柄。DMC 关闭。

[GitHub Release](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.28) · [本地交付件](dist/V3.1.28/README.md) · [资源与验证记录](report/compact_hyperram_v3.1.28.md)

使用 Gowin Programmer 对 `dist/V3.1.28/NES4K_V3.1.28.fs` 执行 SRAM Program and Verify。然后从仓库根目录运行

```powershell
py -3 .\NES_TangNano4K\dist\V3.1.28\load_rom_user1.py D:\path\game.nes --channel 0
py -3 .\NES_TangNano4K\dist\V3.1.28\virtual_controller.py --channel 0
```

方向键移动，Z/X 对应 A/B，Enter 对应 Start，空格对应 Select。加载 ROM 前关闭手柄窗口。

## 历史版本

V3.1.10 将 USER2 固定为 8 位状态扫描，复用扫描寄存器完成状态同步。详见 [版本记录](report/release_v3.1.10.md)。

V3.1.9 精简 JTAG ROM 桥读回及握手寄存器。全量仿真通过，Mario 已上板确认正常。详见 [版本记录](report/release_v3.1.9.md)。

V3.1.8 将 V3.1.6 的 CPU PC 面积优化和 V3.1.7 的 JTAG ROM 透传合入正式版本。全量仿真和 Gowin 构建已通过，尚未上板验证。详见 [版本记录](report/release_v3.1.8.md)。

V3.1.2 修正 PPU 时钟约束相位、帧重锚精灵溢出清除和 CHR 写保护。专项仿真及 Gowin 构建通过，时序尚未签核，实板验证待完成。

## V2 历史说明

本目录是独立的 Tang Nano 4K V2 工程，版本对应 V1.0.120。仓库根目录原有的 Tang Nano 9K 工程继续保留。

## 从仓库根目录构建

在 `D:\2026work\hi631nes` 下执行

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

默认使用 Gowin EDA V1.9.11.03 Education。其他安装位置可传入 `-GowinShell <gw_sh.exe 路径>`。脚本读取 `VERSION`，在 `build/<版本号>/` 下生成工程和中间文件。同版本重建会更新该目录，其他版本和 `dist/` 保持不变。

以 V3.1.40 为例，以下路径相对于 `NES_TangNano4K/`。

| 内容 | 路径 |
|---|---|
| Gowin GUI 工程 | `build/V3.1.40/fpganes_4k.gprj` |
| 综合输出 | `build/V3.1.40/impl/gwsynthesis/` |
| 布线与时序报告 | `build/V3.1.40/impl/pnr/` |
| 位流 | `build/V3.1.40/impl/pnr/NES4K.fs` |
| 仿真和专项测试产物 | `build/V3.1.40/sim/` |

首次运行 `build.ps1` 后，可用 Gowin IDE 打开表中的工程。直接打开源码目录的工程仍会在原位置生成 `impl/`。工程文件列表和综合选项以 `NES/fpganes_4k/fpganes_4k.gprj` 和 `NES/fpganes_4k/impl/project_process_config.json` 为准。请保留这两个输入文件，下次构建会用它们重新生成版本目录中的工程和配置。

经过实板验证的原始发布位流保存在 `dist/V2/NES4K_V2.fs`，重新构建不会覆盖它。

## 专项回归

从仓库根目录执行

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

专项回归覆盖 CPU、PPU、APU、HDMI、HyperRAM、JTAG 和虚拟手柄。测试脚本、仿真模型及参考数据集中在 [tests/](tests/)，仿真产物写入 `build/<版本号>/sim/`。运行完整回归需要 OSS CAD Suite（Verilator 和 Icarus Verilog）、Visual Studio C++ Build Tools、Python、Git Bash 和 Gowin 仿真库。

## ROM 加载（V2.0.8）

V2.0.8 更新 PC 工具，FPGA 使用 V2.0.7 的 `.fs`。先通过 Gowin Programmer 的 SRAM Program and Verify 加载位流，再从仓库根目录运行

```powershell
py -3 .\NES_TangNano4K\dist\V2.0.8\load_rom_user1.py .\NES_TangNano4K\roms\mario.NES --channel 0
```

上述旧版直载脚本支持 Mapper 0 的 iNES 文件，PRG 为 16/32 KiB，CHR 为 0/8 KiB。NES 2.0、Trainer、四屏镜像及其他 Mapper 暂不支持。脚本也接受已准备的 `.bin`，写入后执行全量回读。加载前关闭虚拟手柄窗口。

[工具说明](dist/V2.0.8/README.md) · [交付包](dist/V2.0.8/NES4K_V2.0.8_bundle.zip)

## PC 虚拟手柄

使用包含虚拟手柄修改的新构建 NES4K 位流时，可用 PC 键盘控制 Player 1。原始 `dist/V2/NES4K_V2.fs` 不含此功能。需要 Windows Python、Tkinter 和 Gowin Programmer 随附的 `ftd2xx.dll`。从仓库根目录启动：

```powershell
py -3 .\NES_TangNano4K\tools\virtual_controller.py --channel 0
```

虚拟手柄窗口获得焦点时，Z/X 对应 A/B，空格对应 Select，Enter 对应 Start，方向键控制方向。按键状态只在发生变化时通过 JTAG USER1 发送。窗口失焦和正常关闭时发送全松开状态。默认 DLL 路径见脚本，也可用 `--ftd2xx` 指定其他位置。详细命令协议和硬件接入见 [虚拟手柄设计](docs/virtual_controller_design.md)。

已实板验证的 V2.0.1 交付文件（`.fs`、虚拟手柄和 USER1 ROM 加载脚本及依赖）保存在 [`dist/V2.0.1`](dist/V2.0.1/README.md)，原 `dist/V2` 发布内容保持不变。V2.0.2 候选版本修正 Simple2x 行缓冲写入起点，V2.0.3 关闭 USER1 运行时诊断元数据。V2.0.4 将 HyperRAM 请求探针、CPU/HyperRAM/DMA 周期统计和 USER1/HDMI 运行时诊断纳入 `NES_4K_ENABLE_DIAGNOSTICS`；V2.0.5 再将 NES 的 DMA/ROM/PPU 测试采集及 PPU 帧统计探针也纳入该宏。V2.0.6 为 PPU 到 CHR BSRAM 写数据端增加受限的多周期时序约束；V2.0.7 对 PPU 到 CPURAM DI 的特定路径增加 false path 并输出全局路径明细。V2.0.5 和 V2.0.6 尚未实板验证；V2.0.7 已完成 SRAM Program and Verify，并加载 Mario、USER1 全量回读通过，最后几列画面待确认。默认构建不定义诊断宏，仿真专项脚本按需开启。版本记录见 [`dist/V2.0.5`](dist/V2.0.5/README.md)、[`dist/V2.0.6`](dist/V2.0.6/README.md) 和 [`dist/V2.0.7`](dist/V2.0.7/README.md)。

V2.0.8 更新 PC 端加载器，可直接读取 Mapper 0 的 iNES `.nes`，保留 `.bin` 输入。位流沿用 V2.0.7。使用方法见 [V2.0.8 工具说明](dist/V2.0.8/README.md)。

## 版本与验证

名称表 BSRAM 使用 PPU 下降沿访问，PPU 在上升沿取数。V2 的 Mario、pig、balloon 实板记录和发布限制见 `dist/V2/RELEASE.md`。本仓库重新构建的结果见 [构建验证记录](report/BUILD_VERIFICATION.md)。
