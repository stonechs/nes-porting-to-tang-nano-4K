# Tang Nano 4K NES V3.1.26

在 Tang Nano 4K 上实现带声音的 NES 游戏播放。通过多轮资源优化，整机使用 **3635 LUT、225 ALU**，布线 Logic 为 **3860/4608**。HDMI 输出双 Pulse、Triangle 和 Noise 四通道音频，DMC 关闭。

## 资源优化

- HDMI 行列计数器直接驱动缩放器，省去重复的 VGA 计数逻辑。
- APU 复用双 Pulse 扫频移位器和加法器，精简四通道混音表。
- PPU 主 OAM 与调色板共享存储，二级 OAM 与 TND 混音表共享存储。精灵 DMA 复用源地址，八个精灵槽共用 X 坐标编码器。
- 相比 V3.1.23，Logic 从 4211 降至 3860，节省 351（8.3%）。FF 从 2437 降至 2259，空闲 CLS 从 38 增至 127，BSRAM 保持 10/10。

工程使用高云 HyperRAM IP，物理时钟 150 MHz，用户接口 75 MHz。PRG 存于 HyperRAM，CHR、名称表和二级 OAM 使用片内 BSRAM。

## 下载和运行

[V3.1.26 GitHub Release](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.26) · [本地交付件及使用说明](dist/V3.1.26/README.md)

使用 Gowin Programmer 将 `NES4K_V3.1.26.fs` 通过 SRAM Program and Verify 写入板卡。然后从仓库根目录加载 Mapper 0 ROM，启动虚拟手柄。

```powershell
py -3 .\NES_TangNano4K\dist\V3.1.26\load_rom_user1.py D:\path\to\game.nes --channel 0
py -3 .\NES_TangNano4K\dist\V3.1.26\virtual_controller.py --channel 0
```

方向键移动，Z/X 对应 A/B，Enter 对应 Start，空格对应 Select。加载 ROM 前关闭手柄窗口。本版 19 组专项仿真通过，实板 SRAM 校验和 Pig 全量回读通过，CPU 暂停已解除。画面、声音及手柄尚未确认。

[精灵与显示优化](docs/sprite_video_v3.1.26.md) · [主 OAM 和调色板](docs/ppu_palette_v3.1.25.md) · [二级 OAM 和混音表](docs/oam_tnd_v3.1.24.md) · [双 Pulse 扫频优化](docs/pulse_sweep_v3.1.22.md) · [HDMI 优化](docs/hdmi_area_v3.1.20.md)

## 历史版本

V3.1.10 将 USER2 固定为 8 位状态扫描，复用扫描寄存器完成状态同步。详见 [版本记录](docs/release_v3.1.10.md)。

V3.1.9 精简 JTAG ROM 桥读回及握手寄存器。全量仿真通过，Mario 已上板确认正常。详见 [版本记录](docs/release_v3.1.9.md)。

V3.1.8 将 V3.1.6 的 CPU PC 面积优化和 V3.1.7 的 JTAG ROM 透传合入正式版本。全量仿真和 Gowin 构建已通过，尚未上板验证。详见 [版本记录](docs/release_v3.1.8.md)。

V3.1.2 修正 PPU 时钟约束相位、帧重锚精灵溢出清除和 CHR 写保护。专项仿真及 Gowin 构建通过，时序尚未签核，实板验证待完成。

## V2 历史说明

本目录是独立的 Tang Nano 4K V2 工程，版本对应 V1.0.120。仓库根目录原有的 Tang Nano 9K 工程继续保留。

## 从仓库根目录构建

在 `D:\2026work\hi631nes` 下执行

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

默认使用 Gowin EDA V1.9.11.03 Education。其他安装位置可传入 `-GowinShell <gw_sh.exe 路径>`。工程文件为 `NES/fpganes_4k/fpganes_4k.gprj`，生成的位流位于 `NES/fpganes_4k/impl/pnr/NES4K.fs`。以上路径相对于本目录。

经过实板验证的原始发布位流保存在 `dist/V2/NES4K_V2.fs`，重新构建不会覆盖它。

## 专项回归

从仓库根目录执行

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

覆盖名称表下降沿访问、PPUDATA、CHR/JTAG 写入窗口和 HyperRAM 控制器。需要 OSS CAD Suite Verilator、Visual Studio C++ Build Tools，部分脚本还需要 Python。更多测试脚本位于 `NES/fpganes_4k/tests`。

## ROM 加载（V2.0.8）

V2.0.8 更新 PC 工具，FPGA 使用 V2.0.7 的 `.fs`。先通过 Gowin Programmer 的 SRAM Program and Verify 加载位流，再从仓库根目录运行

```powershell
py -3 .\NES_TangNano4K\dist\V2.0.8\load_rom_user1.py .\NES_TangNano4K\roms\mario.NES --channel 0
```

支持 Mapper 0 的 iNES 文件，PRG 为 16/32 KiB，CHR 为 0/8 KiB。NES 2.0、Trainer、四屏镜像及其他 Mapper 暂不支持。脚本也接受已准备的 `.bin`，写入后执行全量回读。加载前关闭虚拟手柄窗口。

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

名称表 BSRAM 使用 PPU 下降沿访问，PPU 在上升沿取数。V2 的 Mario、pig、balloon 实板记录和发布限制见 `dist/V2/RELEASE.md`。本仓库重新构建的结果见 `BUILD_VERIFICATION.md`。
