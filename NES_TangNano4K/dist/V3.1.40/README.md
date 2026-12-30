# Tang Nano 4K NES V3.1.40

本版支持 640×480 HDMI 画面、48 kHz 音频和 JTAG 虚拟手柄。APU 保留 Pulse 1、Pulse 2、Triangle、Noise 四路，DMC 关闭。

## 运行游戏

1. 用 USB 连接 Tang Nano 4K 和 Windows 电脑，用 HDMI 连接显示器。安装 Gowin Programmer 和带 Tkinter 的 Python 3。
2. 在 Gowin Programmer 选择 **SRAM Program and Verify**，加载 `NES4K_V3.1.40.fs`。校验完成后释放 JTAG 连接。断电后需重新下载。
3. 在本目录打开 PowerShell，将第一条命令中的路径换成自己的 iNES 文件。下载器暂停 CPU、写入 ROM、逐字回读，验证通过后解除复位。第二条命令打开手柄窗口。

```powershell
py -3 .\load_rom_user1.py "D:\path\game.nes" --channel 0
py -3 .\virtual_controller.py --channel 0
```

如需指定驱动位置，请在两条命令末尾加上 `--ftd2xx "D:\path\ftd2xx.dll"`，替换为实际路径。请将四个 Python 文件放在同一目录。保持手柄窗口在前台，方向键移动，Z/X 对应 A/B，Enter 对应 Start，空格对应 Select。切换游戏前先关闭手柄窗口。

游戏文件自备。支持 Mapper 0（NROM），16 或 32 KiB PRG，8 KiB CHR ROM 或 CHR RAM。不支持 NES 2.0、Trainer 和四屏镜像。

## Gowin 工程

解压 `Gowin_project_V3.1.40.zip`。使用 Gowin EDA V1.9.11.03 Education，在解压目录运行以下命令。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

构建后可在 Gowin IDE 中打开 `NES_TangNano4K/build/V3.1.40/fpganes_4k.gprj`。位流位于同级的 `impl/pnr/NES4K.fs`。源码工程和约束保留在 `NES_TangNano4K/NES/` 下。

## 版本与验证

相对 V3.1.31，优化了 CPU 微码、加减法和视频计数逻辑。USER1 恢复两级采样。布线后 Logic 从 2,972 降至 2,815（减少 5.3%），其中 2,704 LUT、111 ALU。另使用 1,672 FF、1,964 CLS 和 9 块 BSRAM。

发布位流来自已通过 SRAM 校验的 V3.1.40 实板构建。Pig、Mario 和 Balloon Fight 均通过 JTAG 全量回读并完成实机录像。主线 33 项专项回归、共享 PPU 启动和 5,003 条 nestest 轨迹对照通过。交付工程解压重建后，位流仅生成时间注释不同。`SHA256SUMS.txt` 可用于核对包内文件。

[实机录像](https://stonechs.github.io/nes-porting-to-tang-nano-4K/) · [项目主页](https://github.com/stonechs/nes-porting-to-tang-nano-4K)
