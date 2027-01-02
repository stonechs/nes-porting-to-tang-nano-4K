# Tang Nano 4K NES V3.1.56 游戏下载与手柄使用说明

> [!IMPORTANT]
> **V3.1.56 请使用本包的 `nes_flash.py` 下载游戏。** 临时试玩用 `load`，安装到外置 Flash 用 `install`。请解压到新目录，保留全部脚本和 `service.bin`。请勿混用 V3.1.49 及更早的工具，也不要直接运行 `load_rom_user1.py`。

**包内保留了已通过实板校验的 `NES4K_V3.1.55.fs`。** V3.1.56 更新了 PC 虚拟手柄，已有 V3.1.55 位流的用户只需更新手柄脚本。

从 V3.1.50 起，JTAG 使用 22 位字地址，CHR、配置和有效标记移到了 `0x800000`、`0x802000`、`0x802004`。旧工具会把这些数据写到错误的位置。已安装的 N4K1 游戏可保留。

下载 [NES4K_V3.1.56.zip](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.56/NES4K_V3.1.56.zip) 并完整解压。**只想试玩，选方法一。希望断电后游戏仍在菜单里，选方法二。** 两种方式都直接使用 `.nes` 文件，无需转换成 `.bin`。

| 需求 | 使用的脚本 | 断电后 |
| --- | --- | --- |
| 临时加载一个游戏 | `nes_flash.py load` | 临时游戏消失，已安装的游戏不受影响 |
| 安装游戏、管理槽位 | `nes_flash.py install` 等命令和 `service.bin` | 外置 Flash 保留游戏及默认槽 |
| 键盘控制菜单和游戏 | 双击 `virtual_controller.pyw` | 下次运行时重新打开窗口 |

## 首次连接

1. 用 USB-C 数据线连接开发板和 Windows 电脑，用 HDMI 接显示器。安装 Gowin Programmer、USB 调试器驱动和带 Tkinter 的 64 位 Python 3.12。脚本只用 Python 标准库及驱动提供的 `ftd2xx.dll`，不用安装 pip 包。
2. 在 Gowin Programmer 中选择 **SRAM Program and Verify**，下载 `NES4K_V3.1.55.fs`，看到 `Verify success` 后关闭 Programmer 或释放连接。板上出现游戏菜单，空白 Flash 显示 `NO GAMES FOUND`，此时可以正常下载游戏。
3. 在解压后的目录打开 PowerShell。将下文路径替换成自己的游戏文件，保留路径两边的引号。先检查板卡状态。

```powershell
py -3.12 .\nes_flash.py status
```

显示 `menu=True` 表示菜单已就绪。`status` 只读状态。若显示 `loading=True` 或 `service=True`，等当前操作结束再继续。**同一时间只有一个程序能使用 JTAG。运行下载或管理命令前，先关闭虚拟手柄窗口。**

**临时配置**用 SRAM，断电后会失效。要让开发板上电就能进入菜单，在 Gowin Programmer 中选择 **embFlash Erase,Program,Verify**，使用同一个 `NES4K_V3.1.55.fs` 替换 FPGA 片内配置。编程校验成功后执行 Reprogram，确认重新进入菜单。不要选择 exFlash 操作。此步骤会覆盖原有 FPGA 配置，编程期间不要断电。

**游戏存放在另一颗外置 Flash。** 用下文的 `install` 写入，已有 N4K1 游戏无需重新安装。完整包不含游戏 ROM。

## 方法一　临时试玩

```powershell
py -3.12 .\nes_flash.py load "D:\Games\game.nes"
py -3.12 .\virtual_controller.py --channel 0
```

第一条命令暂停 CPU，写入并回读游戏。出现 `words verified, running` 后游戏开始运行。回读字数随 PRG 大小变化。第二条命令打开手柄窗口。想换游戏时关闭窗口，再用新文件运行这两条命令。临时加载不会在 Flash 菜单里增加项目。

## 方法二　安装到外置 Flash

```powershell
py -3.12 .\nes_flash.py list
py -3.12 .\nes_flash.py install "D:\Games\game.nes"
py -3.12 .\virtual_controller.py
```

`list` 列出 1～63 号槽，`*` 表示默认项。`valid` 表示槽头有效，`invalid` 表示格式异常，`erased` 只代表槽头为空。`part` 表示续槽。工具自动寻找连续的空槽，逐槽检查 11 个 4 KiB 扇区。每个槽容纳 32 KiB PRG，一款游戏占 1、2、4 或 8 槽。只对首槽执行管理命令。写入过程中不要断电、拔线或重新配置 FPGA。

记下 `Auto-selected blank slot 8` 中的实际槽号。工具先写入并校验游戏内容，再写槽头。出现 `Flash slot 8: loaded, running` 表示安装完成，游戏已经启动。再次执行自动安装可能新增同名副本，建议先用 `list` 核对。

### 常用管理命令

下表以 **8 号槽** 为例，请换成自己的实际槽号。除 `status` 外，这些操作可能中断当前游戏，不保留游戏进度。

| 目的 | PowerShell 命令 |
| --- | --- |
| 指定空白槽安装 | `py -3.12 .\nes_flash.py install 8 "D:\Games\game.nes"` |
| 安装时指定菜单名称 | `py -3.12 .\nes_flash.py install "D:\Games\game.nes" --title "GAME.NES"` |
| 比对 Flash 镜像，包含文件名 | `py -3.12 .\nes_flash.py verify 8 "D:\Games\game.nes"` |
| 启动前比对全部 PRG、初始 CHR 和配置 | `py -3.12 .\nes_flash.py check 8 "D:\Games\game.nes"` |
| 直接启动指定游戏 | `py -3.12 .\nes_flash.py select 8` |
| 启动已设置的默认游戏 | `py -3.12 .\nes_flash.py select 0` |
| 返回游戏列表 | `py -3.12 .\nes_flash.py menu` |
| 首次设置默认槽，要求目录为空 | `py -3.12 .\nes_flash.py default 8` |

冷启动时菜单高亮默认项，按 Enter 启动。`list` 和 `delete` 执行后回到菜单。安装时保留文件名和扩展名，屏幕显示前 18 个字符，建议用简短的英文字母、数字和下划线。使用过 `--title` 时，`verify` 也要传入相同的 `--title`。

### 删除、覆盖和更改默认项

**以下操作会永久擦除数据，无法撤销。** 先用 `list` 核对槽号和文件名。下列命令按需单独使用。

- 删除游戏用 `py -3.12 .\nes_flash.py delete 8`。多槽游戏会删除整组。核对提示后输入大写 `DELETE` 确认，其他输入取消。删除默认游戏会改选剩余编号最小的游戏，删空后清除默认目录。
- 仅单槽游戏可覆盖，多槽游戏不能用 `--replace`。覆盖单槽游戏用 `py -3.12 .\nes_flash.py install 8 "D:\Games\new.nes" --replace`。该命令直接擦除目标槽的游戏区，不会再次询问。自动分配不允许使用 `--replace`。
- 修改已有默认项用 `py -3.12 .\nes_flash.py default 8 --replace`。它会擦除并重写默认目录扇区，不会擦除游戏。没有掉电回滚。

## 虚拟手柄和板载按键

Windows 下直接双击 `virtual_controller.pyw`，同目录需保留 `virtual_controller.py`。双击入口只打开手柄窗口。命令行运行 `.py` 会自动切换至 `pythonw.exe`。保持手柄窗口在前台，切换焦点时自动松开按键。Esc 关闭。下载或管理游戏前，请先关闭手柄。

元件面朝上，USB-C 在上。菜单与游戏共用一套按键映射。

| NES | 键盘 | 板载按键 |
| --- | --- | --- |
| A / B | Z / X | 短按左键 / 右键 |
| Start / Select | Enter / 空格 | 单次按住左键 / 右键 3 秒 |
| 左右 | ← / → | 左键双击并按住，初始向左，三击换向 |
| 上下 | ↑ / ↓ | 右键双击并按住，初始向上，三击换向 |

两次点击之间松开不足 300 毫秒，第二次按住约 150 毫秒即输出方向。继续按住不会触发 Start 或 Select。要换向，第二次按下必须在 150 毫秒内松开，第三次按下就会切换并记住新方向。双击或三击前可能先发出 A 或 B。

- **选择并启动**。菜单中右键快速三击切到向下，再双击按住可继续下移。按住左键 3 秒启动。也可直接用键盘 ↑ / ↓ 和 Enter。
- **复位回菜单**。两颗板载键同时连续按满 10 秒。游戏进度会丢失。加载和擦写期间板载输入暂停。键盘 Z+X 不触发硬件复位。
- **删除游戏**。同时按 A+B（键盘 Z+X）请求删除，核对槽号后松开全部按键至少两帧。再单独短按并松开 A 永久删除，按 B 取消。持续按住两键复位不会确认删除。

## 支持范围和排查

- **ROM 格式**　支持 iNES Mapper 0（NROM），16 或 32 KiB PRG，8 KiB CHR ROM 或 CHR RAM。Mapper 1（MMC1）和 Mapper 2（UxROM）支持 32、64、128、256 KiB PRG，仅支持 CHR RAM（iNES 头中 CHR 数量为 0）。MMC1 的 8 KiB 工作 RAM 不保存进度，UxROM 不模拟总线冲突。不支持 NES 2.0、Trainer、四屏镜像或其他 Mapper。V3.1.46 起的 N4K1 槽可以保留，V3.1.45 及更早的旧格式需从原 ROM 重新安装。
- **找不到模块或固件**　将 5 个 `.py` 文件、`virtual_controller.pyw` 和 `service.bin` 放在一起。`load_rom_user1.py`、`tangnano4k_d2xx_user1_scan.py` 和 `tangnano4k_gpio_jtag_loopback.py` 是依赖，不需要单独执行。`service.bin` 是脚本加载的 6502 服务程序，不要用 Programmer 烧写它。
- **找不到 DLL**　默认使用 `C:\Gowin\Gowin_V1.9.11.03_Education_x64\Programmer\bin\ftd2xx.dll`。安装位置不同时，按下面的格式指定实际路径。`nes_flash.py` 的全局选项要放在子命令前。
- **无法连接或读回错误**　检查 USB 数据线、驱动和通道 0，确认其他程序已释放 JTAG，位流版本匹配。写入中断后先检查槽位，不要直接覆盖。若工具提示 CPU 已暂停，在确认没有擦写任务运行后执行 `menu` 返回菜单。
- **无法安装**　仅对已验证的外置 Flash ID `85 60 16` 开放写入。使用 `py -3.12 .\nes_flash.py id` 可读 ID，之后执行 `menu`。槽头已空但主体有残留时，自动安装会跳过该槽。

```powershell
$dll = "D:\Gowin\Programmer\bin\ftd2xx.dll"
py -3.12 .\nes_flash.py --ftd2xx $dll --channel 0 status
py -3.12 .\nes_flash.py --ftd2xx $dll load "D:\Games\game.nes"
py -3.12 .\virtual_controller.py --ftd2xx $dll
```

**V3.1.51 魂斗罗直载记录**　实板首次直载出现红屏，随后三次直载均进入第一关，原因仍待确认。从 Flash 启动已进入第一关。见[实板记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.56/NES_TangNano4K/report/jtag_meta_v3.1.51.md)。

## 重新构建（可选）

直接运行游戏无需编译。开发者可解压 `Gowin_project_V3.1.56.zip`，在解压目录执行下列命令。已验证的工具链为 Gowin EDA V1.9.11.03 Education。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

构建后，在 `NES_TangNano4K\build\V3.1.56\` 下打开 `fpganes_4k.gprj`，位流在 `impl\pnr\NES4K.fs`。工程已内置启动 ROM。若要重新汇编服务程序，使用 `NES_TangNano4K\tools\flash\build_service.ps1 -Cc65 "D:\cc65\bin"`。包内文件可对照 `SHA256SUMS.txt` 校验。独立工程解压重建后，位流与实板版逐行比较只有生成时间不同。

[项目主页](https://github.com/stonechs/nes-porting-to-tang-nano-4K) · [实机录像](https://stonechs.github.io/nes-porting-to-tang-nano-4K/)
