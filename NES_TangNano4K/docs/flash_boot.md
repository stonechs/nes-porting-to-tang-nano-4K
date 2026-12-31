# V3.1.41 · 用 NES 的 6502 安装游戏到外置 Flash

同一个 FPGA 位流负责安装和运行。安装时，PC 经 USER1 临时装入 1 KiB 的 [6502 程序](../tools/flash/service.s)，6502 通过 SPI 操作板载 4 MiB Flash。运行时，[只读加载器](../NES/fpganes/src/NES4KFlashBoot.v)将所选游戏还原到原来的 PRG 和 CHR 存储区。游戏执行仍从 HyperRAM 取指，无需从 SPI 取指。

本阶段支持原加载器接受的 Mapper 0 游戏，提供 63 个游戏槽和一个默认选择。切换游戏要用 PC，暂时没有板上菜单。外置游戏 Flash 与 FPGA 配置存储分开。**只下载到 SRAM 时，断电后仍要重新配置 FPGA。游戏和默认槽号会保留。**

## 构建和使用

在 `NES_TangNano4K` 目录下执行。构建位流使用原有 Gowin EDA 工具链，汇编服务程序使用 ca65、ld65。可给第二条命令加 `-Cc65 '路径\bin'` 指定工具目录。

~~~powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\flash\build_service.ps1
~~~

用 Gowin Programmer 的 SRAM Program and Verify 下载 `build/V3.1.41/impl/pnr/NES4K.fs`。`build/V3.1.41/service.bin` 由 Python 自动装入，只在使用服务程序时需要。工具复用 [V3.1.40 加载器](../dist/V3.1.40/load_rom_user1.py) 和 FTDI D2XX，实测 Python 3.12、通道 0。使用前关闭虚拟手柄，避免争用 JTAG。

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

若目录无效或 CRC 不符，硬件保持游戏无效，等待 JTAG。可以用 `select` 选择其他正常槽，也可沿用原有直载方式，不改变 Flash。服务操作失败后同样可通过这两个途径恢复。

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
| `A004–A007` | 大端 CRC16 和其按位取反值 |
| `A008–A0FF` | 用 `FF` 补齐最后一页 |
| `A100–AFFF` | 最后一个可擦扇区的余量 |
| `B000–FFFF` | 保留，主机工具不擦写 |

HyperRAM 就绪后先清除有效标志。加载器只发 `03h` 读命令，把 32 KiB PRG 读两遍形成 64 KiB 镜像，再读 CHR 和标志。每个 32 位字都通过原有加载桥等待 ACK。CRC 覆盖展开后的前 `0x12004` 字节，初值 `FFFF`、多项式 `1021`，对应 Python `binascii.crc_hqx`。校验通过才向 `0x12004` 写入 `0x4C53454E`。游戏镜像不能置位服务模式。

## 6502 与 JTAG 接口

USER1 写入服务标志 `0x80000100` 后，6502 在 `$FC00–$FFFF` 执行服务程序。`$FB00` 起四个字节依次为操作、槽号、起始页和页数。`$8000–$BFFF` 暂存至多 64 页，每页 256 字节。6502 负责读 ID、检查空白、写使能、页编程、轮询忙位、擦除和校验。普通游戏模式下 SPI 片选保持无效。

| 地址 | 功能 |
| --- | --- |
| CPU `$5000` | 写入启动单字节 SPI 交换，读出接收字节 |
| CPU `$5001` | 写 0 选中，写 1 释放 |
| CPU `$5002` | 读位 7 查询忙，写入向回复寄存器追加一个字节 |
| CPU `$5003` | 写入完成码 |
| USER1 `0x12020` | 高 16 位 `4E34`，位 13～8 为加载器槽号，低四位从高到低为服务、失败、有效、忙。HOLD 后写 `0x4E344B00 OR 槽号` 触发加载 |
| USER1 `0x12024` | 高 24 位为回复，低字节 `80` 成功、`E1` 参数错误、`E2` 非空或比对错误、`E3` 写使能失败、`E4` 超时 |

状态和回复读取不会复位 CPU。`status` 的槽号记录最近一次 Flash 选择，JTAG 直载后不能据此辨认当前游戏。SPI 移位器由启动和服务程序共用，使用 PPU 域，SCLK 约 2.679 MHz。原理图 U11 的 CS、CLK、MOSI、MISO 对应引脚 2、1、48、47，工程将 MSPI 复用为普通 I/O。[Sipeed 3603 原理图](https://dl.sipeed.com/fileList/TANG/Nano%204K/HDK/02_Schematic/Tang_Nano_4K_3603_Schematic_.pdf) · [PUYA P25Q32H 手册](https://www.puyasemi.com/download_path/%E6%95%B0%E6%8D%AE%E6%89%8B%E5%86%8C/Flash%20%E8%8A%AF%E7%89%87/P25Q32H_Datasheet_V1.4.pdf)

[查看本版仿真、资源和实板结果](../report/flash_boot_v3.1.41.md)
