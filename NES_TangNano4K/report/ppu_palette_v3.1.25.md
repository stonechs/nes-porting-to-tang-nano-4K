# V3.1.25 · 主 OAM 与调色板共用 BSRAM

2026-12-24，基于已通过 Pig 实板观察的 V3.1.24（`1a9f0ac`），工作树 `D:\2026work\experiments\nes325-area`，分支 `exp/nes325-area`。基线位流 SHA256 为 `15E9DF7EAECAD121CC9A0F11021BD3EDDE7445C612A6BDB3033BA42474068EBE`。两版均面向 GW1NSR-LV4CQN48PC6/I5，使用 Gowin EDA V1.9.11.03 Education。保留 CPU、PPU、四通道 APU、HDMI 音频、Gowin HyperRAM、PRG 字缓存、JTAG 和虚拟手柄。DMC 和 UART 沿用关闭配置。

## 选用方案 C

V3.1.24 已用满十块 BSRAM，主 OAM 只使用其中一块的 256 字节。调色板的 25 个有效颜色用 150 个 FF 保存，并有组合读选择器。两个存储区分别由 CPU 端口 $2004、$2007 写入，同一拍不能同时选中，所以可以共用一个写端口。精灵评估器写二级 OAM 时仍可同时写主 OAM 或调色板。

[OamPaletteRam](../NES/fpganes/src/ppu.v) 例化一块 2048×8 的 SDPB。物理字节地址如下。

| 字节地址 | 用途 | 访问规则 |
|---|---|---|
| 0–255 | 主 OAM | 保持 $2004 读写。属性字节写入时与 0xE3 相与 |
| 256–287 | 调色板 | 低 6 位有效，INIT_RAM_08 保存原上电颜色 |
| 288–2047 | 未用 | 本轮不分配 |

调色板沿用 V3.1.24 的行为。索引低两位为零时读背景色，$00 与 $10 可写该颜色，其他低两位为零的写入忽略。灰度在读出之后处理。未额外修改 NES 调色板仿真精度。4K 顶层通过 [NES](../NES/fpganes/src/nes.v) 的共享配置启用新路径，独立 PPU 可用 `SHARE_PALETTE=0` 对照。

### 一个像素周期的读写顺序

[分频器](../NES/fpganes/src/NESClockGen.v) 保持 75 MHz ÷ 14 的 PPU 和 ÷ 7 的 RAM 读时钟。两块 SDPB 的读上升沿一起提前一个用户时钟。[SDC](../NES/fpganes_4k/src/NES4K_V1_0_120.sdc) 将首个读时钟的边沿序号调整为 `{5 13 19}`，只新增路径报告，未添加时序例外。

| 相对 PPU 上升沿的 75 MHz 周期 | 主 OAM / 调色板 | 二级 OAM / TND |
|---:|---|---|
| 0 | 提交上一拍的 CPU 或 DMA 写入 | 提交评估器写入 |
| 3 | 读主 OAM | 读二级 OAM |
| 7 | PPU 下降沿锁存主 OAM | 锁存二级 OAM |
| 10 | 读当前像素或 CPU 选择的颜色 | 读四通道 TND 曲线 |
| 14 | PPU 上升沿，CPU 取数、Simple2x 写像素 | 使用精灵数据并锁存混音结果 |

调色板输出在第二个读时隙后才有效。现有 CPU 和 [Simple2x](../NES/fpganes/src/hq2x.v) 在上升沿采样，不增加整拍延迟。今后若增加半拍采样颜色的模块，需要重新处理这个接口。两块 RAM 每次读出距消费边沿均有 4 个用户周期，约 53.33 ns。

## 构建和调试记录

| 候选 | 布线 Logic | FF | 空闲 CLS | 全局 setup / hold 端点 | 结论 |
|---|---:|---:|---:|---:|---|
| V3.1.24 | 4130 | 2448 | 50 | 960 / 0 | 基线 |
| A | 3999 | 2297 | 91 | 794 / 0 | 保持第 4、11 拍取数。读出到 CHR 数据端最差 −6.122 ns |
| B | 3969 | 2297 | 106 | 810 / 0 | 第 3、10 拍取数，读出 +8.317 ns，时隙选择到读地址仅 +0.293 ns |
| C | 3980 | 2297 | 110 | 800 / 0 | 用 syn_keep 保留镜像译码，选择到读地址 +4.814 ns，空闲 CLS 最多 |
| D | 3962 | 2297 | 105 | 800 / 2 | 将属性掩码移到读端。HyperRAM 到 JTAG 的 ACK、读数据出现 −0.234、−0.013 ns hold，未采用 |

整机以 `NES4K.rpt.txt` 为准。C 从 3905 LUT + 225 ALU 降到 3755 LUT + 225 ALU，Logic 节省 150（3.63%），寄存器减少 151（6.17%）。CLS 由 2254 降到 2194，BSRAM 均为 2 SP、7 SDPB、1 pROMX9。Logic 和 CLS 的计量单位不同，不能把剩余 628 个 Logic 当作可独立放置的空闲单元。

综合层级取 `NES4K_syn_rsc.xml`，父级含子级。工具重新映射会影响未改动的模块。

| 层级 | 基线 LUT | C LUT | 基线 FF | C FF |
|---|---:|---:|---:|---:|
| NES | 2113 | 1958 | 1050 | 899 |
| PPU | 848 | 705 | 558 | 407 |
| PPU 精灵评估及原主 OAM | 101 | 64 | 25 | 16 |
| PPU 独立调色板 | 179 | 0 | 150 | 0 |
| PPU 新共享存储 | 0 | 69 | 0 | 8 |
| 二级 OAM / TND | 9 | 9 | 24 | 24 |
| APU | 546 | 540 | 289 | 289 |
| CPU | 460 | 438 | 114 | 114 |
| HDMI 发送 | 405 | 409 | 297 | 297 |
| 存储控制器 | 928 | 930 | 781 | 781 |

## 布线后时序

| 时钟 | 目标 MHz | 基线 Fmax MHz | C Fmax MHz |
|---|---:|---:|---:|
| PPU | 5.357 | 7.613 | 8.617 |
| HyperRAM 用户 | 75 | 78.993 | 75.281 |
| HDMI 像素 | 25.2 | 55.209 | 52.422 |

三个域的域内检查通过。75 MHz 用户域余量很小，重新布线后需复核。新增主 OAM 与调色板相关报告如下，单位 ns。

| 路径 | setup | hold |
|---|---:|---:|
| 时隙选择到 B 口地址 | 4.814 | 6.534 |
| PPU 到 RAM 读时钟域 | 16.931 | 54.940 |
| A 口写地址 | 163.546 | 1.722 |
| A 口写使能 | 165.313 | 3.710 |
| A 口数据，所有来源 | −22.834 | 1.989 |
| B 口输出，所有去向 | 5.552 | 43.609 |

另查 PPU 域到写数据端 setup 为 +54.202 ns，读输出到行缓冲为 +39.560 ns。负余量起于 `memory/gowin_bridge/rword_2_s0/Q`，止于 `nes/ppu/packed_ram.storage/ram/DI[7]`。CPU 访问 PPU 时读总线选择 PPU，DMA 写 $2004 时使用先前锁存的 `sprite_dma_lastval`。报告反映的是跨域组合连通性，未据此豁免该路径。全局仍有 800 个 setup 违例端点，0 个 hold 违例端点，TCK 和时钟关系告警仍在。全局时序未签核。

## 仿真与复现

以下 15 项专项仿真均通过，包括默认 NROM 启动及其共享配置。未运行完整 test.ps1。

在实验工作树根目录执行。使用 Verilator 5.055 devel、VS 2022 C++ Build Tools 和 Gowin 的 `gw1n/prim_sim.v`。NROM 启动脚本通过 Git Bash 和 MinGW 构建。

```powershell
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
foreach ($name in @('apu_rom','nes_clock_gen','ppu_sprite_pipeline','ppu_top_sprite',
    'ppu_unit_core','ppu_ppudata_stress','ppu_sprite_frame_count','ppu_sprite_window_probe',
    'apu_dmc_trim','hdmi_ecp5','frame_reanchor_end_to_end','ppu_oam_palette','nrom_prg_start')) {
    powershell -ExecutionPolicy Bypass -File "$tests\run_${name}_tb.ps1"
    if ($LASTEXITCODE) { throw $name }
}
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File "$tests\run_nrom_prg_start_tb.ps1" -SharedPPU
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

- [共享调色板对照](../NES/fpganes_4k/tests/ppu_oam_palette_tb.sv)在实际消费边沿对比独立调色板与新共享实现。93,836 拍无差异，含 59,204 次颜色变化、1,710 个精灵像素、424 次两块存储同时写入。覆盖初始化、32 个调色板地址、写屏蔽、灰度、CE、全部 256 个主 OAM 地址和渲染。
- [CPU 指令级回读](../NES/fpganes_4k/tests/nrom_prg_start_tb.sv)启用两块共享 RAM，用合成测试程序从 $2004、$2007 读回，再检查 CPU 向零页写出的值。OAM 属性写入 FF 后读回 E3，调色板 $3F01 写入 2A 后读回 2A。PRG 应答模型等待计数 0、7、30 下各通过两次检查，随后启用渲染。计数是仿真激励，不能据此推断实际 HyperRAM 访问时间。
- 共享 TND 与原混音值对照 2,356 组，OAM 比较 6,261 次，四通道运行 35,000 拍通过。APU 基线对照覆盖每通道 32,768 组扫频输入和 1,411,798 拍。
- 时钟、精灵流水线、PPU 核心、PPUDATA、帧计数和窗口探针、DMC 裁剪、HDMI 640×480 与 48 kHz 音频封包、帧同步专项通过。

## 本地位流

C 复建文件为 `NES_TangNano4K/NES/fpganes_4k/impl/pnr/NES4K.fs`，备份在 `build/final/NES4K.fs`。SHA256 为 `D604B25FF8552E1F9A9B89C8B73E06794B8DA89F603C9C08AC99E0729D114B69`。两次 C 构建的 784 行位流只有第 19 行生成时间注释不同，布线资源和 Fmax 一致。

## 2026-12-24 · 无头实板验证

对提交 `3a3656f` 的 C 复建位流执行实板验证。扫描时显式指定 `--cable-index 0` 会优先选中 GWU2X 并报连接失败，扫描没有执行写入。改用 `--cable "Gowin USB Cable(FT2CH)" --channel 0 --frequency 2.5MHz` 后识别到一颗 GW1NSR-4C（ID `0x0100981B`）。Gowin Programmer 操作 4 写入易失 SRAM 并回读校验，均达 100%，报告 `Verify success`。User Code `0x0000E674` 与位流头一致，Status Code `0x0003B020`。没有写 Flash。

使用与 V3.1.24 相同的本地 `pig.NES`（SHA256 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`）。沿用依赖齐全的 `dist/V3.1.20/load_rom_user1.py`，通道 0，标称 TCK 1 MHz。输入 24,592 字节，生成 18,434 个 32 位字（73,736 字节），全量回读逐字节一致。HOLD、WRITE、READBACK、RESUME 的 USER2 依次为 `0x10`、`0x30`、`0x10`、`0x00`，CPU 暂停已解除。加载器耗时 4.758 秒。

本地日志位于 `build/scan_board_v3.1.25.log`、`build/program_v3.1.25.log`、`build/pig_v3.1.25.log`。用户随后确认 Pig 实板显示正常。未单独检查调色板、精灵或滚动场景，HDMI 音频尚未确认。本次未加载 Mario。
