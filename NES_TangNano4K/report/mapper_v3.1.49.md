# V3.1.49 · Mapper 2 与 Mapper 1 + CHR RAM

2026-12-31，基线 V3.1.48（`406393e`）。范围为 4K 主工程、6502 菜单和源码目录的下载工具。原 9K 工程、已发布文件和实板 Flash 均未改动。使用方法见[游戏下载与槽位说明](../docs/flash_boot.md)。

## 新增的地址映射

| CPU / PPU 窗口 | Mapper 2 | Mapper 1 |
| --- | --- | --- |
| CPU `$8000–$BFFF` | 写寄存器选择 16 KiB 页 | 模式 0、1 选择偶数页，模式 2 固定首页，模式 3 选择任意页 |
| CPU `$C000–$FFFF` | 固定最后一页 | 模式 0、1 选相邻奇数页，模式 2 选择任意页，模式 3 固定末页 |
| CPU `$6000–$7FFF` | 未映射 | HyperRAM `0x3C0000–0x3C1FFF`，PRG 寄存器 D4 置位时禁止访问 |
| PPU `$0000–$1FFF` | 8 KiB 线性 CHR RAM | 8 KiB 线性模式或分别选择两个 4 KiB 窗口，每个窗口使用对应页号的最低位 |
| 名称表 | iNES 水平或垂直镜像 | 两种单屏、垂直、水平镜像 |

[4K Mapper](../NES/fpganes/src/mmu.v)在复位后选择第 0 页和固定末页。MMC1 每次取 D0，从最低位开始串行写入。第 5 次写的地址决定目标寄存器。D7 清除未完成的序列并强制固定末页模式。连续 CPU 写周期只采纳第一次移位，D7 复位仍有效。对照 [NESdev 的 MMC1 编程说明](https://www.nesdev.org/wiki/Programming_MMC1)和 [UxROM 说明](https://www.nesdev.org/wiki/UxROM)。

[CPU 请求逻辑](../NES/fpganes/src/nes.v)保留原有的 PRG 读请求条件。写 `$8000–$FFFF` 只更新 Mapper，游戏运行时只有 MMC1 工作 RAM 能产生外存写请求。PRG ROM 位于 HyperRAM 起始的 256 KiB，缓存标签使用映射后的物理字地址，写 RAM 时失效。CPU 内部 2 KiB 工作 RAM 保持在原 BSRAM。PPU 图案表只切换片内地址 A12，名称表只选择 A10，均保留下降沿访问。

[USER1](../NES/fpganes/src/NES4KJtagRomBridge.v)保留 16 位字地址计数器，通过 `0x12020` 选择 64 KiB PRG 窗口。CHR、配置字、有效字地址不动。Flash 以 32 KiB 为一段，6502 先验证整组槽头，再通过 `$5004` 选择目标段。链接结果为 2,006 字节代码及数据、6 字节向量，启动 ROM 剩 36 字节。

## 构建结果

Gowin EDA V1.9.11.03 Education。同一 4K 器件，约束未改动，以下取各版 `impl/pnr/NES4K.rpt.txt`。

| 布线资源 | V3.1.48 | V3.1.49 | 增量 |
| --- | ---: | ---: | ---: |
| Logic | 3,010 | 3,177 / 4,608 | +167 |
| Register（含 I/O） | 1,762 | 1,789 | +27 |
| CLS | 2,023 | 2,059 / 2,304 | +36 |
| BSRAM | 10 | 10 / 10 | 0 |

本版 3,177 Logic 包含 3,046 LUT 和 131 ALU。综合层次报告中，新 `nes/multi_mapper` 自身占 48 LUT、18 REG。JTAG 桥由 150 LUT、40 REG 增至 164 LUT、42 REG。整机增量还包含缓存标签、请求译码、物理地址及写掩码等逻辑，综合层次 LUT 与布线 Logic 口径不同。

| 时钟 | 目标 MHz | 布线后同域 Fmax MHz |
| --- | ---: | ---: |
| HyperRAM 用户域 | 75.000 | 79.926 |
| PPU | 5.357 | 8.752 |
| HDMI 像素 | 25.200 | 50.867 |

全局 STA 从 323 个 setup、0 个 hold 违例端点变为 363 个 setup、0 个 hold。报告中 `memory/compact_bridge/rword_8_s0/Q` 到 `nes/multi_mapper/bank_4_s0/CE` 的时钟关系为 13.333 ns，数据路径延迟 41.625 ns，slack 为 −27.161 ns。该寄存器的 D 端也有 −26.886 ns。外存返回和 Mapper 更新受握手与 CPU 写周期控制，仿真通过不能代替这条路径的时序签核。本轮没有增加例外。

位流为 `build/V3.1.49/impl/pnr/NES4K.fs`，SHA256 为 `FCFA03F3D6F54A86CECE9FB38456A4A447CD0168CA4F157E355E8FF0F4AA3306`。

## 可复现验证

在 `NES_TangNano4K` 目录执行。生成的诊断程序和测试镜像只写入版本构建目录。

~~~powershell
py -3.12 -B -m unittest discover -s tools/tests
py -3.12 -B -m unittest discover -s tests
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_compact_hyperram_tb.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_flash_tb.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1
~~~

- Python 两组共 37 项通过，覆盖各档容量、连续分配、整组预检、拒绝越界、首槽最后发布、覆盖保护、读回失败保持暂停。单独遍历槽头低 16 位的 65,536 种组合，主机验证器与启动程序所规定的 24 个有效编码一致。另将本地 13 个 Mapper 0 文件与旧版逐字节比对，USER1 数据和 Flash 镜像均相同。
- Icarus 独立验证 NROM 镜像、UxROM 容量掩码、MMC1 全部 PRG 模式、连续写抑制、串行复位、CHR 换页和四种名称表镜像。另用真实紧凑 PHY RTL 和数字引脚模型，经 USER1 总线写入四页不同数据，6502 在第 15 页复位，切到第 8 页，再经 `$6003` 把 `0x42` 送到 CPU 工作 RAM。邻字节未改变。初测断言误把 CPU 字节序当作 DQ 顺序，按高字节先发送修正了测试下标。
- Verilator 使用[自编的 6502 程序](../tests/make_mapper_fixture.py)和主机工具生成的槽位镜像。SPI 模型连接实际启动 ROM、菜单、CPU 和 PPU，HyperRAM 用可变 ACK 接口模型。MMC1 的 64 KiB 游戏从第 0 页切到第 2 页，验证工作 RAM 和 CHR 地址 `0x201005`。UxROM 的 256 KiB 游戏从第 0 页切到第 14 页，固定第 15 页，验证 CHR 地址 `0x200005`。续槽归属错误时拒绝启动。菜单删除双槽游戏时只擦除对应的 22 个扇区。旧版单槽启动、按键返回、删除及默认游戏回退回归通过。

**验证边界**　未上板，未使用商业 Mapper 1/2 游戏。未模拟 UxROM 总线冲突、MMC1 特殊板型或电池存档。现有板卡上的游戏和默认目录没有擦写。
