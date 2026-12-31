# V3.1.43 · 用 NES 的 6502 安装和加载 Flash 游戏

同一个 FPGA 位流负责安装和运行。安装时，PC 经 USER1 临时装入 1 KiB 的 [6502 程序](../tools/flash/service.s)，6502 通过 SPI 操作板载 4 MiB Flash。启动时，6502 运行[片内启动程序](../tools/flash/boot.s)，将所选游戏还原到原来的 PRG 和 CHR 存储区。游戏执行仍从 HyperRAM 取指，无需从 SPI 取指。

本阶段支持原加载器接受的 Mapper 0 游戏，提供 63 个游戏槽和一个默认选择。切换游戏要用 PC，暂时没有板上菜单。外置游戏 Flash 与 FPGA 配置存储分开。**只下载到 SRAM 时，断电后仍要重新配置 FPGA。游戏和默认槽号会保留。**

## 构建和使用

在 `NES_TangNano4K` 目录下执行。构建位流使用原有 Gowin EDA 工具链，汇编服务程序使用 ca65、ld65。可给第二条命令加 `-Cc65 '路径\bin'` 指定工具目录。

~~~powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\flash\build_service.ps1
~~~

用 Gowin Programmer 的 SRAM Program and Verify 下载 `build/V3.1.43/impl/pnr/NES4K.fs`。`build/V3.1.43/service.bin` 由 Python 自动装入，只在使用服务程序时需要。工具复用 [V3.1.40 加载器](../dist/V3.1.40/load_rom_user1.py) 和 FTDI D2XX，实测 Python 3.12、通道 0。使用前关闭虚拟手柄，避免争用 JTAG。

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

第 10 块 BSRAM 配置为 2,048 × 8 位只读存储器，使用 PPU 下降沿取数。配置完成或 USER1 选槽时，先清除游戏有效标志。HyperRAM 就绪后，6502 从 `$FFFC–$FFFD` 读到指向 `$F800` 的启动向量。此时保持彩条，HOLD 只暂停游戏，允许启动程序执行。

- 启动期间，CPU 读 `$8000–$FFFF` 按地址低 11 位访问启动 ROM。写同一窗口则通过原有 REQ/ACK 握手访问 HyperRAM，按地址低两位选择字节。游戏阶段恢复 NROM 只读映射。普通 USER1 仍整字读写。
- 软件只发 SPI `03h` 读命令。对 32 KiB PRG 读取两遍，用 `$5004` 的位 0 选择 64 KiB 镜像的下半或上半。第二遍后连续读取 8 KiB CHR，关闭渲染，通过 `$2006/$2007` 写入图案表，最后只读取并检查 4 字节 Mapper 标志。
- 启动程序使用 CPU 零页 `$00–$03` 和硬件栈，不占用工作 RAM 存放代码。游戏改写工作 RAM 后仍可重新选槽。完成时切换映射、复位 NES 并从游戏复位向量重新开始。失败时保持游戏无效，可重新选槽或 JTAG 直载。

**V3.1.43 不计算 CRC。** 启动程序在标志合法后提交 Mapper 标志并使 USER1 的 `0x12004` 读回 `0x4C53454E`。它仍禁止游戏镜像开启服务模式，但不能自动发现 PRG 或 CHR 数据损坏。对内容有疑问时，请使用 `check` 和原 ROM 做逐字节比对。

现有 V3.1.41、V3.1.42 游戏槽可直接用，不需要重写。新版 `verify` 忽略旧游戏槽 `0xA004–0xA007` 的四个历史字节，其余内容照常比较。编程后的立即回读仍比较整页。新版工具生成的游戏槽不能通过旧版位流的 CRC 检查。如果要退回旧位流，请保留旧版镜像或使用 JTAG 直载。

## 6502 与 JTAG 接口

USER1 写入服务标志 `0x80000100` 后，6502 在 `$FC00–$FFFF` 执行服务程序。`$FB00` 起四个字节依次为操作、槽号、起始页和页数。`$8000–$BFFF` 暂存至多 64 页，每页 256 字节。6502 负责读 ID、检查空白、写使能、页编程、轮询忙位、擦除和校验。普通游戏模式下 SPI 片选保持无效。

| 地址 | 功能 |
| --- | --- |
| CPU `$5000` | 写入启动单字节 SPI 交换，读出接收字节 |
| CPU `$5001` | 写 0 选中，写 1 释放，读为请求槽号 |
| CPU `$5002` | 读位 7 查询忙，写入向回复寄存器追加一个字节 |
| CPU `$5003` | 服务程序写完成码。启动程序写入 Mapper 标志第二字节，位 5 为 1 表示失败 |
| CPU `$5004` | 启动程序写 PRG 半区选择 |
| CPU `$5005` | 启动程序发布目录中选出的槽号 |
| USER1 `0x12020` | 高 16 位 `4E34`，位 13～8 为加载器槽号，低四位从高到低为服务、失败、有效、忙。HOLD 后写 `0x4E344B00 OR 槽号` 触发加载 |
| USER1 `0x12024` | 高 24 位为回复，低字节 `80` 成功、`E1` 参数错误、`E2` 非空或比对错误、`E3` 写使能失败、`E4` 超时 |

状态和回复读取不会复位 CPU。`status` 的槽号记录最近一次 Flash 选择，JTAG 直载后不能据此辨认当前游戏。SPI 移位器由启动和服务程序共用，使用 PPU 域，SCLK 约 2.679 MHz。原理图 U11 的 CS、CLK、MOSI、MISO 对应引脚 2、1、48、47，工程将 MSPI 复用为普通 I/O。[Sipeed 3603 原理图](https://dl.sipeed.com/fileList/TANG/Nano%204K/HDK/02_Schematic/Tang_Nano_4K_3603_Schematic_.pdf) · [PUYA P25Q32H 手册](https://www.puyasemi.com/download_path/%E6%95%B0%E6%8D%AE%E6%89%8B%E5%86%8C/Flash%20%E8%8A%AF%E7%89%87/P25Q32H_Datasheet_V1.4.pdf)

[V3.1.43 无 CRC 启动与资源分析](../report/flash_boot_v3.1.43.md) · [V3.1.42 启动验证](../report/flash_boot_v3.1.42.md) · [V3.1.41 原硬件加载器验证](../report/flash_boot_v3.1.41.md)
