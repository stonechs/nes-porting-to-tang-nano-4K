# Tang Nano 4K NES V3.1.26 有声版

在 Tang Nano 4K 上用 **3,635 个 LUT** 实现 NES 游戏画面和 HDMI 音频。输出为 640×480、60 Hz，音频采样率为 48 kHz。支持双 Pulse、Triangle 和 Noise 四通道，DMC 关闭。

## 本版更新

相比上个公开版本 V3.1.23，整机布线 Logic 从 4,211 降至 **3,860/4,608**，减少 **351（8.3%）**。寄存器从 2,437 降至 2,259，空闲 CLS 从 38 增至 127。使用 225 个 ALU 和 10/10 块 BSRAM。

- 主 OAM 与调色板共享一块 BSRAM，二级 OAM 与四通道混音中的 TND 查找表共享另一块。
- 精灵 DMA 复用源地址，八个精灵槽共用 X 坐标编码器。
- 缩放器直接使用 HDMI 行列计数，用五个输出像素显示两个源像素。保留开机彩条和帧同步。

## 下载与运行

建议下载 [NES4K_V3.1.26.zip 完整包](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.26/NES4K_V3.1.26.zip) 并解压。包内有位流、四个 Python 文件、Gowin 工程压缩包和校验清单。请自行提供 ROM。

1. 在 Windows 上准备 Python 3、Tkinter 和 Gowin Programmer。连接板载 USB 调试器和 HDMI 显示器。
2. 在 Gowin Programmer 中选择 **SRAM Program and Verify**，写入 `NES4K_V3.1.26.fs`。断电后需重新加载。
3. 关闭占用 JTAG 的程序。在解压目录打开 PowerShell，将示例路径换成自己的游戏文件，依次运行以下命令。

```powershell
py -3 .\load_rom_user1.py "D:\path\to\game.nes" --channel 0
py -3 .\virtual_controller.py --channel 0
```

加载器直接接受 Mapper 0 的 iNES 文件，支持 16/32 KiB PRG 和 0/8 KiB CHR。它会暂停 CPU、写入、全量回读，再恢复运行。请将 `tangnano4k_d2xx_user1_scan.py` 和 `tangnano4k_gpio_jtag_loopback.py` 与加载器放在同一目录。若 Gowin 安装在其他位置，可为两个命令添加 `--ftd2xx "实际路径\ftd2xx.dll"`。

虚拟手柄窗口获得焦点后，方向键控制移动，Z 和 X 分别对应 A 和 B，Enter 对应 Start，空格对应 Select。切换 ROM 前先关闭手柄窗口，释放 JTAG。

## 工程与验证

解压 `Gowin_project_V3.1.26.zip` 后打开 `NES_TangNano4K/NES/fpganes_4k/fpganes_4k.gprj`。保留随附的 `impl/project_process_config.json`，顶层为 `NES_TN4K`，语言为 SystemVerilog 2017。命令行构建可在工程压缩包解压根目录执行以下命令。

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

Gowin EDA V1.9.11.03 Education 构建通过，19 组专项仿真通过。发布位流已通过实板 SRAM 编程和校验，User Code 为 `0x0000B532`。Pig 的 73,736 字节全量回读一致，CPU 暂停已解除。尚未确认本版实板画面、音频及手柄表现。

[详细设计与验证记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.26/NES_TangNano4K/docs/sprite_video_v3.1.26.md)
