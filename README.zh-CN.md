| [English](./README.md) | **简体中文** |
| :---: | :---: |

# 在 Tang Nano 4K 上运行有声 NES

**[▶ 在线看实机演示](https://stonechs.github.io/nes-porting-to-tang-nano-4K/)** · 《三只小猪》《超级马里奥兄弟》《气球大战》均为 HDMI 实机录制，带游戏原声。

一块 Sipeed Tang Nano 4K 就能运行 NES 游戏，通过同一根 HDMI 线输出 **640×480 画面和 48 kHz 音频**。6502 CPU、PPU、四路音频、HyperRAM 控制器和 JTAG 加载器都在 FPGA 上运行。将位流写入 FPGA 片内 Flash、把游戏安装到外置 Flash 后，接上电源和显示器就能用板载双键选游戏，也可以连接电脑用键盘控制。

[下载 V3.1.56](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.56/NES4K_V3.1.56.zip) · [发布说明](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.56) · [运行游戏](#运行游戏) · [4K 工程说明](NES_TangNano4K/README.md) · [移植复盘](NES_TangNano4K/docs/NES_TangNano4K_development_retrospective.md) · [原版 9K 工程](#原版-9k-工程)

## 有声实机演示

| 《三只小猪》 · `pig.nes` | 《超级马里奥兄弟》 · `mario.nes` | 《气球大战》 · `balloon.nes` |
| :---: | :---: | :---: |
| [![《三只小猪》里，小猪坐在悬崖旁的吊篮中，狼乘气球升起](NES_TangNano4K/docs/screenshots/pig.png)](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/pig.mp4) | [![马里奥在 1-1 关走向栗宝宝和问号砖块](NES_TangNano4K/docs/screenshots/mario.png)](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/mario.mp4) | [![《气球大战》第一座小岛上空的三名对手](NES_TangNano4K/docs/screenshots/balloon.png)](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/balloon.mp4) |
| [▶ 18 秒](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/pig.mp4) · [查看截图](NES_TangNano4K/docs/screenshots/pig.png) | [▶ 15 秒](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/mario.mp4) · [查看截图](NES_TangNano4K/docs/screenshots/mario.png) | [▶ 17 秒](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/balloon.mp4) · [查看截图](NES_TangNano4K/docs/screenshots/balloon.png) |

点击截图即可在浏览器中播放对应视频，也可以[在同一页面观看三段演示](https://stonechs.github.io/nes-porting-to-tang-nano-4K/)。如需离线观看，下载完整仓库后，在本地打开 `NES_TangNano4K/docs/videos/index.html`。

三段视频录自 **V3.1.40**，三个游戏的 ROM 都通过了 JTAG 全量回读校验。

## 《魂斗罗》第一关 · 丛林

![Tang Nano 4K 实机运行《魂斗罗》第一关，主角站在水面上方的丛林平台上](NES_TangNano4K/docs/screenshots/contra.png)

这张截图通过 HDMI 采集自 **V3.1.51** 实板。游戏从板载外置 Flash 启动，使用 Mapper 2（UxROM）、128 KiB PRG ROM 和 8 KiB CHR RAM。[查看实板验证记录](NES_TangNano4K/report/jtag_meta_v3.1.51.md)

## 运行游戏

**V3.1.56 完整包包含实板验证过的 V3.1.55 位流和新版 Windows 手柄。** 已经使用该位流的用户只需更新手柄脚本。下载游戏请用包内的 `nes_flash.py`，V3.1.49 及更早的下载器地址不兼容。包内不含游戏 ROM。

请自备 iNES 游戏。支持 Mapper 0（NROM）和使用 CHR RAM 的 Mapper 1（MMC1）、Mapper 2（UxROM）。[下载与手柄说明](NES_TangNano4K/dist/V3.1.56/README.md)列出了容量限制和 Flash 管理命令。

1. 用 USB 连接 Windows 电脑，用 HDMI 连接显示器。安装带 Tkinter 的 Python 3.12 和 Gowin Programmer。
2. 将完整包解压到新目录。在 Gowin Programmer 中对 `NES4K_V3.1.55.fs` 执行 **SRAM Program and Verify**，完成后释放 JTAG。
3. 在解压目录打开 PowerShell。将示例路径换成自己的 ROM，先直载游戏，再打开手柄。

```powershell
py -3.12 .\nes_flash.py load "D:\path\game.nes"
py -3.12 .\virtual_controller.py
```

要保存到外置 Flash，在第一条命令中将 `load` 换成 `install`。下载前关闭手柄窗口。若需指定 DLL 路径，把 `--ftd2xx "D:\path\ftd2xx.dll"` 放在 `load` 或 `install` 之前，手柄脚本则放在命令末尾。

### 键盘手柄

也可以直接双击 `virtual_controller.pyw`，只打开手柄窗口。请把它和 `virtual_controller.py` 放在一起，并保持窗口处于前台。切换到其他窗口时，脚本会自动松开所有按键。

| 键盘 | NES 手柄 |
|---|---|
| ↑ ↓ ← → | 方向键 |
| Z | A |
| X | B |
| 回车 | Start（开始） |
| 空格 | Select（选择） |

**换游戏时**，先关闭手柄窗口，再用新的 ROM 路径依次运行上面两条命令。只要开发板没有断电，就无需重新下载位流。

### 板载双键与独立启动

元件面朝上，USB-C 在上。**双击按住重复当前方向，三击才换向**。例如，右键快速三击切换到向下，再双击按住可继续下移。按住左键 3 秒启动选中的游戏。

| 操作 | 左键 | 右键 |
|---|---|---|
| 短按 | A | B |
| 双击，第二次按住 | 水平方向，初始向左 | 垂直方向，初始向上 |
| 三击 | 左右切换 | 上下切换 |
| 单次按住 3 秒 | Start | Select |

两键一起按满 **10 秒**复位回菜单。菜单同时按 **A+B**（键盘 Z+X）请求删除。核对槽号，松开所有键后单独按下再松开 A 才会永久删除，按 B 取消。持续按住两键复位不会确认删除。

要让开发板脱离电脑运行，用 Gowin Programmer 的 **embFlash Erase,Program,Verify** 把 `NES4K_V3.1.55.fs` 写入 FPGA 片内配置 Flash。这会替换原有 FPGA 配置。游戏用 `nes_flash.py install` 另行写入外置 Flash。[实板重载验证](NES_TangNano4K/report/pad_gestures_v3.1.55.md#实板验证) · [操作说明](NES_TangNano4K/dist/V3.1.56/README.md)

## 怎样把有声 NES 装进 4K

这个项目基于 [hi631 的 Tang Nano 9K 工程](https://github.com/hi631/tang-nano-9K)和 Ludvig Strigeus 的 fpganes 内核。移植到 4K 后，我们把原先的 PSRAM 接口换成了自研 HyperRAM 控制器，通过 JTAG 加载 ROM 和接收手柄输入。两路脉冲波、一路三角波和一路噪声混合成 16 位 PCM，HDMI 左右声道输出相同的混音。DMC 未启用。

在保留四路音频的情况下，V3.1.19 到 V3.1.40 的**整机布线后逻辑用量降低了 38.0%**。V3.1.40 在 GW1NSR-4C 上用了 2,704 个 LUT 和 111 个 ALU，合计 **2,815 / 4,608 Logic**。

| 版本 | Logic / 4,608 | BSRAM / 10 | 主要变化 |
|---|---:|---:|---|
| [V3.1.55](NES_TangNano4K/report/pad_gestures_v3.1.55.md) | 3,182 | 10 | 共享 6502 微码译码、板载双键手柄，V3.1.56 沿用此位流 |
| [V3.1.51](NES_TangNano4K/report/jtag_meta_v3.1.51.md) | 3,116 | 10 | 外置 Flash 菜单、MMC1 与 UxROM、22 位 JTAG 字地址 |
| [V3.1.40](NES_TangNano4K/report/jtag_sampling_v3.1.40.md) | 2,815 | 9 | 主线 RTL 来自 `61006f4`，优化 CPU 译码，恢复 USER1 两级采样 |
| [V3.1.36](NES_TangNano4K/docs/project_status.md) | 2,881 | 9 | 此前的主线 RTL 对应提交 `401385e` |
| [V3.1.31](NES_TangNano4K/report/microcode_joint_v3.1.31.md) | 2,972 | 9 | 发布版用 LUT 实现 CPU 微码，腾出一块 BSRAM |
| [V3.1.29](NES_TangNano4K/report/area_v3.1.29.md) | 2,803 | 10 | 音频通道共用运算电路，查表分时使用 RAM 读口 |
| [V3.1.28](NES_TangNano4K/report/compact_hyperram_v3.1.28.md) | 3,142 | 10 | 用底层 I/O 原语重写 HyperRAM PHY，每次传输一个 32 位字 |
| [V3.1.19](NES_TangNano4K/report/black_screen_nrom_v3.1.19.md) | 4,543 | 10 | NROM 游戏支持 HDMI 音频输出 |

- **存储访问。** 8 位 CPU 从缓存的 32 位 PRG 字中取出所需字节。HyperRAM 控制器每次只传一个对齐的字。CHR 和名称表放在片内，PPU 取图时无需等待外存。
- **存储和运算复用。** 每个 CPU 周期有三个 PPU 点。每个点给精灵求值保留一次 RAM 读取机会，另一次由操作码译码和两张音频混音表轮流使用。四个音频通道各自保存状态，共用一套更新电路。
- **视频和音频。** [两行缓冲](NES_TangNano4K/report/sprite_video_v3.1.26.md)把 256×240 画面放大到 640×480。[HDMI 音频封包电路](NES_TangNano4K/report/hdmi_area_v3.1.20.md)缓存四组立体声采样，在上一包发送结束前暂存下一组采样。
- **CPU 微码。** 2,048 种操作码与微步骤组合中，有 933 种不可达。译码器利用这些无关项简化逻辑，再通过[共用重复的控制字](NES_TangNano4K/report/cpu_area_v3.1.32.md)减少微码从 BSRAM 移到 LUT 后增加的逻辑开销。

[阅读完整移植复盘](NES_TangNano4K/docs/NES_TangNano4K_development_retrospective.md)（[English](NES_TangNano4K/docs/NES_TangNano4K_development_retrospective.en.md)），了解从 9K 到 4K 的资源取舍、实板故障排查和各版本的布线结果。

## 构建与测试

FPGA 构建使用 Gowin EDA V1.9.11.03 Education。仿真回归需要 Verilator、Visual Studio C++ Build Tools 和 Python。请在仓库根目录执行以下命令。

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

构建和仿真产物按 `VERSION` 写入 `NES_TangNano4K/build/<版本号>/`。Gowin 工程和位流路径见[构建说明](NES_TangNano4K/README.md)。

脚本构建和测试的是当前检出的源码。如需复现 V3.1.40 发布版，请直接使用发布包中的位流。

---

## 原版 9K 工程

以下文章和截图展示了 **[hi631 的 Tang Nano 9K 上游项目](https://github.com/hi631/tang-nano-9K)的主要成果**。hi631 在 9K 上运行了 BASIC、CP/M 和 DOS，还为 NES 实现了 USB 手柄、HDMI 音频输出和 SD 卡启动。本项目的 4K 移植以其中的 NES 工程为基础。

下列链接指向 hi631 在 Qiita 上发表的日文原文。

1. [在 Tang Nano 9K 上运行 BASIC](https://qiita.com/hi631/items/9c0428a3f046c7b1db47)
2. [在 Tang Nano 9K 上运行 CP/M-80](https://qiita.com/hi631/items/cffb0329c0eb778cff21)
3. [在 Tang Nano 9K 上运行 CP/M-68K](https://qiita.com/hi631/items/dd2eb4f89e73a66f532f)
4. [用单颗 FPGA 运行 DOS](https://qiita.com/hi631/items/8b847f3415743b602766)
5. [用单颗 FPGA 运行 NES](https://qiita.com/hi631/items/27330b1d433ea947a13d)
6. [通过 USB 为 NES 连接游戏手柄](https://qiita.com/hi631/items/4f263ca676e4be14b9f8)
7. [用 DRAM 实现 CHR ROM，支持更大容量的卡带](https://qiita.com/hi631/items/e171fe63a5e93fd410f8)
8. [通过 HDMI 输出 NES 音频并从 SD 卡启动](https://qiita.com/hi631/items/7079518a6d49ee9f7b21)

### CP/M-68K

![CP/M-68K 硬件与接线](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/04bb533a-64a9-0db2-2c0f-77b1332238f6.jpeg)
![CP/M-68K 运行画面](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ff26e75b-a2c7-96b1-a79f-c0a3e1f35949.jpeg)

### DOS

![DOS 硬件与接线](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/81a0ebfa-e9f2-d781-0b1c-865803d10830.jpeg)
![DOS 运行画面](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/c19e357a-5f68-42fd-7972-9b0480a0034c.jpeg)

### NES

![NES 硬件与接线](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/435c4344-4c81-e7c0-7587-43263bf0ed56.jpeg)
![NES 运行画面](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ac3194fa-8cd1-27ce-225a-1ec7147433b2.jpeg)
