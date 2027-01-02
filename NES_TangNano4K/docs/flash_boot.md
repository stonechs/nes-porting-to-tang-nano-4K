# V3.1.53 · 多 Mapper 游戏菜单与 Flash 管理

使用 [V3.1.51 完整包](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.51/NES4K_V3.1.51.zip) 时，请按[游戏下载脚本与手柄使用说明](../dist/V3.1.51/README.md)操作。发布包的脚本和 `service.bin` 放在同一目录。下文命令适用于源码工作区。

**V3.1.46 的 N4K1 游戏槽可以直接保留。** V3.1.45 及更早的游戏槽不会出现在菜单里，直接选槽也会拒绝启动。迁移需用原始 `.nes` 文件重新安装，原来的默认目录和槽号可继续使用。请同时更新位流、`nes_flash.py` 和 `service.bin`。

同一个 FPGA 位流负责安装和运行。安装时，PC 经 USER1 临时装入 1 KiB 的 [6502 程序](../tools/flash/service.s)，6502 通过 SPI 操作板载 4 MiB Flash。启动时，6502 运行[片内启动程序](../tools/flash/boot.s)，将所选游戏还原到原来的 PRG 和 CHR 存储区。游戏执行仍从 HyperRAM 取指，无需从 SPI 取指。

共有 63 个物理游戏槽。外置游戏 Flash 与 FPGA 配置存储分开。**只下载到 SRAM 时，断电后仍要重新配置 FPGA。游戏和默认槽号会保留。**

## 支持的卡带

| iNES Mapper | PRG ROM | 图案数据 | 占用槽数 |
| --- | --- | --- | --- |
| 0 · NROM | 16 / 32 KiB | 8 KiB CHR ROM 或 RAM | 1 |
| 2 · UxROM | 32 / 64 / 128 / 256 KiB | 8 KiB CHR RAM | 1 / 2 / 4 / 8 |
| 1 · MMC1 | 32 / 64 / 128 / 256 KiB | 8 KiB CHR RAM | 1 / 2 / 4 / 8 |

**先试运行，再决定是否安装。** 在本目录执行 `py -3.12 -B tools/flash/nes_flash.py load .\roms\game.nes`，将文件名换成自己的游戏。直载只写运行内存，全部回读通过后释放 CPU。**V3.1.50 和 V3.1.51 位流均需配套使用源码版 `nes_flash.py`。** V3.1.49 及更早的脚本会把 CHR 和配置写到现在的 HyperRAM 区域，不能正确启动。新工具连接时先读元数据并检查 USER2 错误位。

Mapper 1 和 2 要求 iNES 头的 CHR 数量为 0。没有新增 PPU 外存访问。Mapper 2 不模拟总线冲突。Mapper 1 支持一块 8 KiB 易失 PRG RAM，所有游戏共用，切换时不保证清零。**即使卡带标记带电池，进度也不会保存到 Flash。** 不支持大于 256 KiB 的 PRG、额外 RAM 分页、特殊板型接线、NES 2.0、Trainer 或四屏镜像。

安装命令不带槽号时，程序寻找足够的连续空槽。以 128 KiB 游戏为例，若从 12 号开始，则 12～15 号属于同一游戏。菜单只列出 12 号，PC 的 `list` 将后面三个标为 `part`。启动、设默认、校验和删除都指定首槽 12。安装前检查整组，先校验各续槽，再发布首槽。**删除会擦除整组游戏区。** 多槽游戏不能用 `--replace` 覆盖，也不能单独覆盖续槽。断电留下的不完整组会被跳过，不会自动修复。

## 用手柄选游戏

配置 FPGA 后，6502 扫描 Flash，HDMI 显示游戏列表。黄色箭头指向默认游戏。默认目录缺失或默认槽无效时选中第一个有效槽。空槽和不支持的 Mapper 标志会被跳过。没有有效槽时显示 `NO GAMES FOUND`，可以从 PC 安装游戏或直载 ROM。

![实板 HDMI 菜单，7 个游戏，默认选中 1 号槽](screenshots/boot_menu_v3.1.47.png)

在 `NES_TangNano4K` 目录执行以下命令打开虚拟手柄。让手柄窗口保持焦点。

~~~powershell
py -3.12 -B dist/V3.1.40/virtual_controller.py
~~~

- **板载按键（V3.1.53 起）** 元件面朝上，USB-C 在上、HDMI 在下。按右键向下移动光标，按左键启动当前游戏。仅选游戏时无需连接 PC 或打开虚拟手柄。实体键不提供删除确认。
- **↑ / ↓** 每次按下移动一项，长按不重复。每页 8 项，跨页自动换页，首尾循环。左侧数字是实际槽号，右上角是有效游戏总数。
- **Enter（Start）** 加载高亮游戏，启动时间随 PRG 容量增加。菜单不会超时自动进入游戏，也不会改写默认槽。
- **X（B）** 请求删除光标所在的游戏。核对画面底部的槽号和箭头旁的文件名，松开全部按键，再单独按 **Z（A）** 永久删除，或按 **X** 取消。按住 X 或同时按 X、Z 不会确认。删除成功后自动刷新列表。遇到 `DELETE FAILED`，按键返回后先检查槽位。
- **板载复位** 元件面朝上，USB-C 在上、HDMI 在下。游戏中按一下 USB-C 左边靠 Sipeed 标志的按钮（[USR_KEY_2，15 脚](https://raw.githubusercontent.com/sipeed/sipeed_wiki/main/docs/hardware/zh/tang/Tang-Nano/assets/Tang_nano_4K_0813.jpg)），即可回到菜单，光标回到默认游戏。支持从 Flash 启动和 JTAG 直载的游戏。当前进度会丢失，游戏文件及默认设置不变。虚拟手柄可以保持连接。
- **按键时间** 板载键没有消抖或自动连发。菜单每帧读取手柄，极短的点按可能错过采样。连续操作时请在两次按压之间松开。复制游戏、运行 Flash 服务、擦除或主机 HOLD 时不接收板载键操作。切换界面时按住左键不会立即触发下一次操作。游戏中右键无操作。
- **PC 返回菜单** 先关闭虚拟手柄，执行 `py -3.12 -B tools/flash/nes_flash.py menu`，再打开手柄。

![两个同名游戏，箭头和提示均指向临时测试槽 08](screenshots/delete_confirm_v3.1.47.png)

菜单由[6502 汇编程序](../tools/flash/menu.inc)在板上绘制。板载按键和 PC 的 JTAG 虚拟手柄共用[虚拟手柄状态寄存器](virtual_controller_design.md)。安装与比对文件名来自命令行传入的文件名，含扩展名，不含路径。

## 构建和使用

在 `NES_TangNano4K` 目录下执行。构建位流使用原有 Gowin EDA 工具链，汇编服务程序使用 ca65、ld65。可给第二条命令加 `-Cc65 '路径\bin'` 指定工具目录。

~~~powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\flash\build_service.ps1
~~~

用 Gowin Programmer 的 SRAM Program and Verify 下载 `build/V3.1.51/impl/pnr/NES4K.fs`。`build/V3.1.51/service.bin` 由 Python 自动装入，只在使用服务程序时需要。工具复用 [V3.1.40 加载器](../dist/V3.1.40/load_rom_user1.py) 和 FTDI D2XX，实测 Python 3.12、通道 0。使用前关闭虚拟手柄，避免争用 JTAG。

启动 ROM 的初始化数据已经包含在 [NES4KBootRom.v](../NES/fpganes/src/NES4KBootRom.v) 中。直接构建 FPGA 时无需汇编器。修改 `boot.s` 或 `menu.inc` 后先运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tools/flash/build_boot.ps1 -Update`，再构建位流。不加 `-Update` 时脚本只汇编并核对 ROM，不改 RTL。

PC 可跳过菜单直接选槽。`select` 重启游戏，不保存当前进度。`status` 仅读状态，菜单等待时显示 `menu=True valid=False`。`select 0` 依照默认目录直接启动。下列命令按需选择。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py status
py -3.12 -B tools/flash/nes_flash.py menu
py -3.12 -B tools/flash/nes_flash.py select 2
py -3.12 -B tools/flash/nes_flash.py select 0
~~~

### 自动安装与删除

关闭虚拟手柄后，按需执行以下命令。`list` 和 `delete` 会中断当前游戏，执行完返回菜单。安装成功后直接启动新游戏。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py list
py -3.12 -B tools/flash/nes_flash.py install .\roms\chase.nes
~~~

`list` 显示槽号、文件名和默认标记 `*`。状态根据前 136 字节判断，`valid` 表示槽头有效，`invalid` 表示格式或标志异常，`erased` 只表示槽头全为 FF。省略槽号时，工具从 1 到 63 依次找槽头全空的候选槽，再检查其前 11 个扇区共 45,056 字节。若主体有残留数据就继续找，通信错误则停止。没有可用槽时不会覆盖游戏。自动分配不能配合 `--replace` 使用。

PC 删除时先用 `list` 查清实际槽号。例如要删除 **8 号槽**，执行 `py -3.12 -B tools/flash/nes_flash.py delete 8`，核对文件名再输入大写 `DELETE`。其他输入取消。脚本可用 `--yes` 跳过确认。

**删除不可撤销。** 两种方式都只接受有效游戏，逐扇区擦除并判空，保留该槽末尾 20 KiB。删除默认游戏时，默认目录改为剩余有效槽中编号最小的一个。删除最后一个默认游戏时清空目录。删除其他游戏不写目录。擦写期间不要断电，若中断可能留下无效槽或残余数据，自动分配会跳过它。仅普通单槽游戏可在确认内容可丢弃后指定槽号覆盖。

### 指定槽位与校验

以下以空白的 1 号槽为例。`id` 会用服务程序替换 RAM 中正在运行的游戏。`install` 完成写入、逐字节校验和加载。`verify` 让 6502 直接比对 Flash 内容。`check` 则重新加载后暂停 CPU，通过 JTAG 比对全部 PRG、CHR 和元数据（16～64 KiB 游戏共 18,434 个 32 位字，256 KiB 游戏共 67,586 个字），成功后恢复 CPU。`default` 先验证目标能加载，再写入默认选择并按默认路径启动。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py id
py -3.12 -B tools/flash/nes_flash.py install 1 .\roms\chase.nes
py -3.12 -B tools/flash/nes_flash.py verify 1 .\roms\chase.nes
py -3.12 -B tools/flash/nes_flash.py check 1 .\roms\chase.nes
py -3.12 -B tools/flash/nes_flash.py default 1
~~~

安装时默认保留文件名的大小写和扩展名，以 UTF-8 编码，超出 128 字节时截到最后一个完整字符。菜单只显示前 18 个字符，英文字母转大写，字库未覆盖的字符显示为 `?`。可用 `--title` 指定别名。`verify` 比较包括名称在内的整个镜像，改名后需传入原文件名或安装时使用的别名。`check` 只比较加载后的 PRG、CHR 和卡带元数据。

**覆盖会永久删除目标扇区的原内容。** 默认先检查所有目标扇区，只要有一个字节不是 `FF` 就停下。仅在确认可丢弃时给 `install` 或 `default` 加 `--replace`。前者擦除该槽起始的 11 个 4 KiB 扇区，后者擦除 `0x00F000–0x00FFFF` 一整个扇区。安装和更改默认选择都没有掉电回滚。当前主机工具仅允许对实测 ID `85 60 16` 写入。

PC 直接启动时，若目录、槽号或 Mapper 标志无效，游戏有效字为 0。可使用 `menu` 返回列表、`select` 选择其他正常槽或使用源码版工具直载。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py --channel 0 load .\roms\chase.nes
~~~

## 地址和校验

保留 `0x000000–0x00EFFF`。默认目录位于 `0x00F000`，前四字节为 ASCII `N4K` 和一个值为 1～63 的字节。槽 n 的基地址为 `n << 16`。每个物理槽的有效镜像为 41,216 字节。覆盖时先擦除包含槽头的第一个扇区，再依次擦除其余十个扇区。按 16 KiB、16 KiB、8 KiB 三批写入并核对 PRG 和 CHR，最后写入并核对 256 字节槽头。数据阶段失败时不会发布新槽头。

| 槽内偏移 | 内容 |
| --- | --- |
| `0000–007F` | UTF-8 文件名，最多 128 字节，空余补 `00` |
| `0080–0083` | 首槽为 ASCII `N4K1`，续槽为 `N4KC` |
| `0084–0087` | 首槽为小端配置字，位 15 表示 CHR RAM，位 14 表示垂直镜像，位 10～8 为 16 KiB 页数的以 2 为底的对数，位 1～0 为 Mapper 编号。续槽依次存首槽号、从 1 开始的分段序号、配置字低两字节 |
| `0088–00FF` | 保留，填 `FF` |
| `0100–80FF` | 32 KiB PRG，16 KiB 游戏复制两遍 |
| `8100–A0FF` | 8 KiB CHR，CHR RAM 初值为零 |
| `A100–AFFF` | 最后一个擦除扇区的余量 |
| `B000–FFFF` | 保留，主机工具不擦写 |

## 启动过程

[复位逻辑](../NES/fpganes/src/NES4KFlashBoot.v)将低有效按键同步到 PPU 域，借用已有的 60 Hz 帧脉冲采样。连续两帧按下时产生一次重启请求，连续两帧松开才重新允许触发。请求使卡带有效位清零，配置字变为 `0x40000000`。6502 从启动 ROM 复位向量开始执行，忽略游戏留在零页 `$02` 的旧槽号。进入菜单时先采样当前手柄，避免仍按住的 Start 直接启动游戏。见[按键验证记录](../report/flash_boot_v3.1.48.md)。

第 10 块 BSRAM 配置为 2,048 × 8 位只读存储器，使用 PPU 下降沿取数。配置完成或 6502 请求重新启动时，先清除游戏有效标志。HyperRAM 就绪后，6502 从 `$FFFC–$FFFD` 读到指向 `$F800` 的启动向量。菜单显示时，HOLD 让启动程序交出总线，供 PC 载入选槽程序、烧录服务或游戏。实际搬运 PRG/CHR 时显示彩条，HOLD 只暂停随后启动的游戏，不中断搬运。

- 冷启动检查每个槽的 `N4K1` 标记和 Mapper 标志。有效槽号保存到 `$0300–$033E`，只读当前页游戏的文件名。菜单和 PC 直接启动都会在搬运数据前复查槽头。同名文件按左侧槽号区分。
- 菜单把启动 ROM 内的字形写入 CHR RAM，用 PPU 背景显示文字和光标。每帧读取 `$4016`，仅响应按下沿。同页移动只更新两个图块，换页时暂时关闭渲染。启动游戏后正常的 CHR 搬运会替换菜单字库。
- 启动期间，CPU 读 `$8000–$FFFF` 按地址低 11 位访问启动 ROM。写同一窗口则通过原有 REQ/ACK 握手访问 HyperRAM，按地址低两位选择字节。游戏阶段由 Mapper 选择 PRG 窗口。普通 USER1 仍整字读写。
- 加载游戏使用 SPI `03h` 读命令。每槽从偏移 `0x0100` 读取 32 KiB PRG，通过 `$5004` 的低 3 位选择目标段。单槽游戏重复一次以兼容旧 64 KiB 回读区。最后从末槽连续读取 8 KiB CHR，关闭渲染，经 `$2006/$2007` 写入图案表。
- 确认删除后，6502 在片内启动 ROM 中复查目标槽号、槽头及 JEDEC ID `85 60 16`。每次擦写先发 `06h` 并检查写使能，用 `20h` 擦除 4 KiB 扇区，用 `05h` 限次轮询忙状态，逐字节读回判空。如需设置新的默认槽，用 `02h` 写目录前四字节并核对。擦除时位 30 标记忙，完成后重新扫描。菜单删除不依赖 PC 服务程序。
- 启动程序使用 CPU 零页 `$00–$13`、硬件栈和槽号表，不占用工作 RAM 存放代码。游戏改写工作 RAM 后仍可重新选槽。完成时切换映射、复位 NES 并从游戏复位向量重新开始。失败时保持游戏无效，可重新选槽或 JTAG 直载。

**从 V3.1.43 开始不计算 CRC。** 启动程序在标志合法后提交 Mapper 标志并使 USER1 的 `0x802004` 读回 `0x4C53454E`。它仍禁止游戏镜像开启服务模式，但不能自动发现 PRG 或 CHR 数据损坏。对内容有疑问时，请使用 `check` 和原 ROM 做逐字节比对。

服务程序不再跳过 `0xA004–0xA007`。这些字节现在是 CHR 数据，必须参与逐字节校验。

## 6502 和主机的分工

[板上 SPI 外设](../NES/fpganes/src/NES4KFlashBoot.v)只接受 CPU 的寄存器访问。引脚、移位器和片选控制不连接 JTAG 总线。普通游戏阶段禁止访问 SPI。系统控制部分处理启动 ROM 映射和卡带切换。

| CPU 地址 | 功能 |
| --- | --- |
| `$5000` | 写入启动单字节 SPI 交换，读出接收字节 |
| `$5001` | 写 0 选中，写 1 释放 |
| `$5002` | 读位 7 查询 SPI 忙 |
| `$5003` | 系统控制。服务程序写 `80` 结束任务，选槽程序写槽号请求重启。启动 ROM 读取位 7 判断是否为软件重启，结束时高两位为 CHR/镜像，位 4～3 为 Mapper，低三位为 PRG 容量编码，位 5 为 1 表示失败 |
| `$5004` | 启动程序选择 32 KiB PRG 段（0～7） |
| `$5005` | 写 `80` 表示菜单可交互，写 1～63 发布实际槽号 |

### 选槽

主机暂停游戏，清除有效字，在 PRG 偏移 `0x7FF0` 写入包含复位向量的 16 字节小程序。6502 从 `$FFF0` 开始执行，将请求槽号写入 CPU 零页 `$02`，再写系统控制寄存器进入启动 ROM。冷启动忽略零页旧值。请求 0 时重新读取 Flash 目录，64 是回到菜单的软件命令。仅在直接启动槽位时，进入启动 ROM 后主机再次 HOLD，以便在游戏改写 CHR 之前进行校验。选槽和状态查询无需另行装入 1 KiB 服务程序。

### 安装及读回

主机将服务程序装到 CPU `$FC00–$FFFF`，将操作码、槽号、起始页、页数写到 `$FB00` 起的四个字节。数据放在 `$8000–$BFFF`，每批至多 64 页。主机先清空 CHR 首字，设置服务标志 `0x80008100` 和有效字，再释放 CPU。服务程序独占 SPI，通过 `$2006/$2007` 将四个结果字节写入 CHR，最后清除卡带有效状态并停止。主机只轮询元数据，确认结束后暂停 CPU，再回读 CHR 首字，避免占用 PPU 正在写入的端口。

操作码 5 批量读取槽头。参数依次为起始槽号、0、记录数（最多 32 条）。第 0 条对应默认目录，其余为各槽起始的 136 字节。结果从 CHR 偏移 4 连续写入，分两批即可读完 64 条记录。

V3.1.50 与 V3.1.51 的 USER1 `SET_ADDR` 仍为 24 位字节地址，要求 4 字节对齐。硬件将地址右移两位装入 22 位字计数器，每传送一个 32 位字自增一次。PRG 从地址 0 连续写入，跨过 64 KiB 时无需切页。CHR 和配置各自设置一次起始地址。原来的 `0x012020` 现在是普通 HyperRAM 地址。CPU 的 Mapper 换页、6502 启动时的 `$5004` 及 Flash 物理布局保持不变。

| USER1 字节地址 | 内容 |
| --- | --- |
| `0x000000–0x3FFFFF` | HyperRAM 接口直通，最后一个字从 `0x3FFFFC` 开始。包含 MMC1 工作 RAM，直载游戏只写实际 PRG 镜像范围 |
| `0x400000–0x7FFFFF` | 未映射，拒绝访问 |
| `0x800000–0x801FFF` | 片内 CHR RAM。服务结束时首字存放回复。最低字节为结果码，高 24 位为回复。加载游戏后恢复为图案数据 |
| `0x802000` | 卡带配置字。位 31 标记服务程序或软件重启来源，位 30 表示正在加载，位 29 表示菜单可交互，位 21～16 记录实际槽号。送给游戏 Mapper 前会屏蔽加载和槽号字段 |
| `0x802004` | 卡带有效字。运行游戏或服务程序时为 `0x4C53454E`，无效时为 0 |
| `0x802008–0x80201F` | 可选只读诊断寄存器，默认构建关闭。其余未映射地址均拒绝访问 |

结果码 `80` 表示成功，`E1` 参数错误，`E2` 非空或比对错误，`E3` 写使能失败，`E4` 超时。读 ID 时的 `0x85601680` 表示芯片 ID 为 `85 60 16` 且操作成功。执行 `id` 后 CPU 暂停，使用 `select 0` 恢复默认游戏。

`status` 仅读配置和有效字，不复位 CPU。直载游戏的槽号为 0。执行 `check` 时，主机会把预期槽号加入原始镜像的配置字，再比较全部 18,434 个字。SPI 移位器由启动和服务程序共用，使用 PPU 域，SCLK 约 2.679 MHz。原理图 U11 的 CS、CLK、MOSI、MISO 对应引脚 2、1、48、47，工程将 MSPI 复用为普通 I/O。[Sipeed 3603 原理图](https://dl.sipeed.com/fileList/TANG/Nano%204K/HDK/02_Schematic/Tang_Nano_4K_3603_Schematic_.pdf) · [PUYA P25Q32H 手册](https://www.puyasemi.com/download_path/%E6%95%B0%E6%8D%AE%E6%89%8B%E5%86%8C/Flash%20%E8%8A%AF%E7%89%87/P25Q32H_Datasheet_V1.4.pdf)

[V3.1.47 自动分配与删除实测](../report/flash_boot_v3.1.47.md) · [V3.1.46 槽头迁移与实测](../report/flash_boot_v3.1.46.md) · [V3.1.45 菜单实测](../report/flash_boot_v3.1.45.md) · [V3.1.44 SPI 与 JTAG 解耦](../report/flash_boot_v3.1.44.md) · [V3.1.43 无 CRC 启动与资源分析](../report/flash_boot_v3.1.43.md) · [V3.1.42 启动验证](../report/flash_boot_v3.1.42.md) · [V3.1.41 原硬件加载器验证](../report/flash_boot_v3.1.41.md)
