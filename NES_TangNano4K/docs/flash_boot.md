# V3.1.44 · 用 NES 的 6502 安装和加载 Flash 游戏

同一个 FPGA 位流负责安装和运行。安装时，PC 经 USER1 临时装入 1 KiB 的 [6502 程序](../tools/flash/service.s)，6502 通过 SPI 操作板载 4 MiB Flash。启动时，6502 运行[片内启动程序](../tools/flash/boot.s)，将所选游戏还原到原来的 PRG 和 CHR 存储区。游戏执行仍从 HyperRAM 取指，无需从 SPI 取指。

本阶段支持原加载器接受的 Mapper 0 游戏，提供 63 个游戏槽和一个默认选择。切换游戏要用 PC，暂时没有板上菜单。外置游戏 Flash 与 FPGA 配置存储分开。**只下载到 SRAM 时，断电后仍要重新配置 FPGA。游戏和默认槽号会保留。**

**请配套使用 V3.1.44 的位流、`nes_flash.py` 和 `service.bin`。** 本版移除了 USER1 的 `0x12020` 和 `0x12024`。旧的 Flash 管理工具不能控制新版位流。游戏槽内容、目录和普通 USER1 ROM 直载协议不变。

## 构建和使用

在 `NES_TangNano4K` 目录下执行。构建位流使用原有 Gowin EDA 工具链，汇编服务程序使用 ca65、ld65。可给第二条命令加 `-Cc65 '路径\bin'` 指定工具目录。

~~~powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\flash\build_service.ps1
~~~

用 Gowin Programmer 的 SRAM Program and Verify 下载 `build/V3.1.44/impl/pnr/NES4K.fs`。`build/V3.1.44/service.bin` 由 Python 自动装入，只在使用服务程序时需要。工具复用 [V3.1.40 加载器](../dist/V3.1.40/load_rom_user1.py) 和 FTDI D2XX，实测 Python 3.12、通道 0。使用前关闭虚拟手柄，避免争用 JTAG。

启动 ROM 的初始化数据已经包含在 [NES4KBootRom.v](../NES/fpganes/src/NES4KBootRom.v) 中。直接构建 FPGA 时无需汇编器。修改 `boot.s` 后先运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tools/flash/build_boot.ps1 -Update`，再构建位流。不加 `-Update` 时脚本只汇编并核对 ROM，不改 RTL。

已有游戏时仅需下面的命令。`select` 会重启游戏，不保存当前进度。`status` 仅读状态，`select 0` 重新读取默认选择。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py status
py -3.12 -B tools/flash/nes_flash.py select 2
py -3.12 -B tools/flash/nes_flash.py select 0
~~~

首次安装到空白槽的示例，ROM 文件由使用者提供。`id` 会用服务程序替换 RAM 中正在运行的游戏。`install` 完成写入、逐字节校验和加载。`verify` 让 6502 直接比对 Flash 内容。`check` 则重新加载后暂停 CPU，通过 JTAG 比对全部 18,434 个 32 位字，成功后恢复 CPU。`default` 先验证目标能加载，再写入默认选择并按默认路径启动。

~~~powershell
py -3.12 -B tools/flash/nes_flash.py id
py -3.12 -B tools/flash/nes_flash.py install 1 .\roms\mario.NES
py -3.12 -B tools/flash/nes_flash.py verify 1 .\roms\mario.NES
py -3.12 -B tools/flash/nes_flash.py check 1 .\roms\mario.NES
py -3.12 -B tools/flash/nes_flash.py default 1
~~~

**覆盖会永久删除目标扇区的原内容。** 默认先检查所有目标扇区，只要有一个字节不是 `FF` 就停下。仅在确认可丢弃时给 `install` 或 `default` 加 `--replace`。前者擦除该槽起始的 11 个 4 KiB 扇区，后者擦除 `0x00F000–0x00FFFF` 一整个扇区。安装和更改默认选择都没有掉电回滚。当前主机工具仅允许对实测 ID `85 60 16` 写入。

若目录、槽号或 Mapper 标志无效，硬件保持游戏无效，等待 JTAG。可以用 `select` 选择其他正常槽，也可沿用原有直载方式，不改变 Flash。服务操作失败后同样可通过这两个途径恢复。

~~~powershell
py -3.12 -B dist/V3.1.40/load_rom_user1.py .\roms\mario.NES --channel 0
~~~

## 地址和校验

保留 `0x000000–0x00EFFF`。默认目录位于 `0x00F000`，前四字节为 ASCII `N4K` 和一个值为 1～63 的字节。槽 n 的基地址为 `n << 16`。工具每槽写入 41,216 字节，分为 16,384、16,384 和 8,448 字节三批。

| 槽内偏移 | 内容 |
| --- | --- |
| `0000–7FFF` | 32 KiB PRG，16 KiB 游戏复制两遍 |
| `8000–9FFF` | 8 KiB CHR，CHR RAM 初始化为零 |
| `A000–A003` | 小端 Mapper 标志，仅允许位 15、14、8 |
| `A004–A007` | 保留。新版写入全 FF，启动时不读取，兼容旧槽中的 CRC 和反码 |
| `A008–A0FF` | 用 `FF` 补齐最后一页 |
| `A100–AFFF` | 最后一个可擦扇区的余量 |
| `B000–FFFF` | 保留，主机工具不擦写 |

## 启动过程

第 10 块 BSRAM 配置为 2,048 × 8 位只读存储器，使用 PPU 下降沿取数。配置完成或 6502 请求重新启动时，先清除游戏有效标志。HyperRAM 就绪后，6502 从 `$FFFC–$FFFD` 读到指向 `$F800` 的启动向量。此时保持彩条，HOLD 只暂停游戏，允许启动程序执行。

- 启动期间，CPU 读 `$8000–$FFFF` 按地址低 11 位访问启动 ROM。写同一窗口则通过原有 REQ/ACK 握手访问 HyperRAM，按地址低两位选择字节。游戏阶段恢复 NROM 只读映射。普通 USER1 仍整字读写。
- 软件只发 SPI `03h` 读命令。对 32 KiB PRG 读取两遍，用 `$5004` 的位 0 选择 64 KiB 镜像的下半或上半。第二遍后连续读取 8 KiB CHR，关闭渲染，通过 `$2006/$2007` 写入图案表，最后只读取并检查 4 字节 Mapper 标志。
- 启动程序使用 CPU 零页 `$00–$03` 和硬件栈，不占用工作 RAM 存放代码。游戏改写工作 RAM 后仍可重新选槽。完成时切换映射、复位 NES 并从游戏复位向量重新开始。失败时保持游戏无效，可重新选槽或 JTAG 直载。

**从 V3.1.43 开始不计算 CRC。** 启动程序在标志合法后提交 Mapper 标志并使 USER1 的 `0x12004` 读回 `0x4C53454E`。它仍禁止游戏镜像开启服务模式，但不能自动发现 PRG 或 CHR 数据损坏。对内容有疑问时，请使用 `check` 和原 ROM 做逐字节比对。

现有 V3.1.41～V3.1.43 游戏槽可直接用，不需要重写。新版 `verify` 忽略旧游戏槽 `0xA004–0xA007` 的四个历史字节，其余内容照常比较。编程后的立即回读仍比较整页。新版工具生成的游戏槽不能通过 V3.1.41 和 V3.1.42 的 CRC 检查。如果要退回旧位流，请保留旧版镜像或使用 JTAG 直载。

## 6502 和主机的分工

[板上 SPI 外设](../NES/fpganes/src/NES4KFlashBoot.v)只接受 CPU 的寄存器访问。引脚、移位器和片选控制不连接 JTAG 总线。普通游戏阶段禁止访问 SPI。系统控制部分处理启动 ROM 映射和卡带切换。

| CPU 地址 | 功能 |
| --- | --- |
| `$5000` | 写入启动单字节 SPI 交换，读出接收字节 |
| `$5001` | 写 0 选中，写 1 释放 |
| `$5002` | 读位 7 查询 SPI 忙 |
| `$5003` | 系统控制。服务程序写 `80` 结束任务，选槽程序写槽号请求重启。启动 ROM 读取位 7 判断是否为软件重启，结束时写 Mapper 标志第二字节，位 5 为 1 表示失败 |
| `$5004` | 启动程序选择 PRG 半区 |
| `$5005` | 启动程序发布实际槽号，供主机核对 |

### 选槽

主机暂停游戏，清除有效字，在 PRG 偏移 `0x7FF0` 写入包含复位向量的 16 字节小程序。6502 从 `$FFF0` 开始执行，将请求槽号写入 CPU 零页 `$02`，再写系统控制寄存器进入启动 ROM。冷启动忽略零页旧值。请求 0 时重新读取 Flash 目录。进入启动 ROM 后主机再次 HOLD，以便在游戏改写 CHR 之前进行校验。选槽和状态查询无需另行装入 1 KiB 服务程序。

### 安装及读回

主机将服务程序装到 CPU `$FC00–$FFFF`，将操作码、槽号、起始页、页数写到 `$FB00` 起的四个字节。数据放在 `$8000–$BFFF`，每批至多 64 页。主机先清空 CHR 首字，设置服务标志 `0x80008100` 和有效字，再释放 CPU。服务程序独占 SPI，通过 `$2006/$2007` 将四个结果字节写入 CHR，最后清除卡带有效状态并停止。主机只轮询元数据，确认结束后暂停 CPU，再回读 CHR 首字，避免占用 PPU 正在写入的端口。

| USER1 字节地址 | 内容 |
| --- | --- |
| `0x10000` | 服务结束时的 CHR 首字。最低字节为结果码，高 24 位为回复。加载游戏后恢复为图案数据 |
| `0x12000` | 卡带配置字。位 31 标记服务程序或软件重启来源，位 30 表示正在加载，位 21～16 记录实际槽号。送给游戏 Mapper 前会屏蔽加载和槽号字段 |
| `0x12004` | 卡带有效字。运行游戏或服务程序时为 `0x4C53454E`，无效时为 0 |

结果码 `80` 表示成功，`E1` 参数错误，`E2` 非空或比对错误，`E3` 写使能失败，`E4` 超时。读 ID 时的 `0x85601680` 表示芯片 ID 为 `85 60 16` 且操作成功。执行 `id` 后 CPU 暂停，使用 `select 0` 恢复默认游戏。

`status` 仅读配置和有效字，不复位 CPU。直载游戏的槽号为 0。执行 `check` 时，主机会把预期槽号加入原始镜像的配置字，再比较全部 18,434 个字。SPI 移位器由启动和服务程序共用，使用 PPU 域，SCLK 约 2.679 MHz。原理图 U11 的 CS、CLK、MOSI、MISO 对应引脚 2、1、48、47，工程将 MSPI 复用为普通 I/O。[Sipeed 3603 原理图](https://dl.sipeed.com/fileList/TANG/Nano%204K/HDK/02_Schematic/Tang_Nano_4K_3603_Schematic_.pdf) · [PUYA P25Q32H 手册](https://www.puyasemi.com/download_path/%E6%95%B0%E6%8D%AE%E6%89%8B%E5%86%8C/Flash%20%E8%8A%AF%E7%89%87/P25Q32H_Datasheet_V1.4.pdf)

[V3.1.44 SPI 与 JTAG 解耦](../report/flash_boot_v3.1.44.md) · [V3.1.43 无 CRC 启动与资源分析](../report/flash_boot_v3.1.43.md) · [V3.1.42 启动验证](../report/flash_boot_v3.1.42.md) · [V3.1.41 原硬件加载器验证](../report/flash_boot_v3.1.41.md)
