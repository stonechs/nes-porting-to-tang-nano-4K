# V3.1.26 精灵与显示资源优化

2026-12-24，基线为已通过 Pig 显示观察的 V3.1.25（`c0f0a4c`）。使用 Gowin EDA V1.9.11.03 Education 和 GW1NSR-LV4CQN48PC6/I5。沿用 75 MHz 用户时钟、5.357 MHz PPU 和 25.2 MHz HDMI 像素时钟，未修改 SDC、CST 或综合选项。保留 CPU、PRG 字缓存、Gowin HyperRAM、PPU、四通道 APU、HDMI 音频、JTAG USER1 加载和虚拟手柄。DMC 和 UART 继续关闭。

## 布线结果

基线报告取自相邻工作树 `nes325-area/build/final`，对应位流 SHA256 为 `D604B25FF8552E1F9A9B89C8B73E06794B8DA89F603C9C08AC99E0729D114B69`。各候选取自本工作树 `build/<候选>/NES4K.rpt.txt` 与 `NES4K_tr_content.html`。每次均完整运行综合和布局布线。A 和 B 分别从基线开始，C、D、E 依次累加。

| 候选 | Logic | FF | 空闲 CLS | 用户域 Fmax MHz | 全局 setup / hold 端点 |
|---|---:|---:|---:|---:|---:|
| V3.1.25 | 3980 | 2297 | 110 | 75.281 | 800 / 0 |
| A 复用 HyperRAM 读回字和地址 | 3960 | 2297 | 89 | 84.248 | 814 / 0 |
| B 复用 DMA 源地址 | 3979 | 2281 | 104 | 78.235 | 804 / 0 |
| C 加精灵 X 计数编码 | 3944 | 2281 | 101 | 80.484 | 800 / 0 |
| D 加 HDMI 坐标直译 | 3882 | 2261 | 134 | 77.331 | 806 / 0 |
| **E 再简化 Simple2x** | **3860** | **2259** | **127** | **88.952** | **810 / 0** |

选择 E。相比基线，Logic 从 3980/4608 降到 3860/4608，减少 120（3.02%）。其中 LUT 从 3755 降到 3635，ALU 保持 225。FF 减少 38。CLS 从 2194/2304 降到 2177/2304。全部 10 块 BSRAM 仍为 2 SP、7 SDPB、1 pROMX9。D 多留 7 个 CLS，E 的 Logic、FF 占用更低，75 MHz 域余量更大。后续若以可放置的空闲 CLS 为优先，可参考 D。

A 在 RTL 中省掉一次数据和标签复制，但整机 FF 未减少，空闲 CLS 减少 21，还会让命中路径依赖外部适配层持续保持读数据。未采用，未对 A 做功能签核。最后保留 V3.1.25 的 PRG 命中、缓存填充、JTAG 和 ACK 流程。不能按源码寄存器声明的位数推算物理节省。

## 实现和接口

- [DMA](../NES/fpganes/src/nes.v) 在 DMC 关闭时直接使用精灵源地址。读未完成时保持读方向，只有在写入 $2004 的阶段才推进源地址。保留请求门控和奇偶相位判断。DMC 开启时仍单独保存地址，以区分两个源。DmaController 增加源地址输出。
- [精灵 X](../NES/fpganes/src/ppu.v) 在 SpriteSet 的入口将 X 的高低四位分别编码，链内八个槽共享入口编码器。0 到 15 依次映射到 `0 1 3 7 F E D A 5 B 6 C 9 2 4 8`。每个四位计数器减一只需右移并补反馈位，低位从零回绕时高位减一，全部为零时转入像素移位。SpriteSet 外部仍传二进制 X，内部 Sprite 的 X 和级联总线使用编码值。仿真探针改为显示 X 编码。
- [HDMI 坐标](../NES/fpganes/src/NES_TN4K.v) 直接复用发送器的 800×525 光栅。行预取在 x=799，后续 x=0…638 推进读相位。原 (-65,-4) 帧事件对应 (735,520)，末个可见像素仍为 (639,479)。保留 RGB 寄存一级、开机彩条与四行提前量。旧 VGA 计数器仅留在 HQ2x 分支。若换分辨率，须同步调整译码及对应测试。
- [Simple2x](../NES/fpganes/src/hq2x.v) 将 11 位 read_x 输入改为单比特 read_active。三位相位按 0…4 循环，在相位 2、4 消费后推进源列，两列依次重复 3 和 2 次。行首预取优先。双时钟存储、行缓冲分区选择和帧重锚策略未改。

## 综合层级

`NES4K_syn_rsc.xml` 给出布局前 LUT 与 FF。父层包含子层，顶层自身和 NES 自身两行只列本层。工具对未变模块也会重新映射，因此候选之间的整机差值不能全部算到单个功能上。

| 层级 | 基线 LUT | E LUT | 基线 FF | E FF |
|---|---:|---:|---:|---:|
| 顶层自身 | 132 | 114 | 12 | 12 |
| VGA → NES4KVideoTiming | 36 | 10 | 32 | 12 |
| Simple2x | 24 | 19 | 28 | 26 |
| NES 含子层 | 1958 | 1894 | 899 | 883 |
| NES 自身 | 215 | 197 | 38 | 22 |
| DMA | 39 | 23 | 26 | 26 |
| PPU 含子层 | 705 | 689 | 407 | 407 |
| SpriteSet 含八槽 | 300 | 292 | 216 | 216 |
| CPU | 438 | 435 | 114 | 114 |
| 四通道 APU | 540 | 531 | 289 | 289 |
| HDMI 发送器 | 409 | 405 | 297 | 297 |
| 存储控制器 | 930 | 927 | 781 | 781 |

## STA

| 时钟 | 目标 MHz | 基线 Fmax MHz | E Fmax MHz |
|---|---:|---:|---:|
| PPU | 5.357 | 8.617 | 8.916 |
| HyperRAM 用户 | 75 | 75.281 | 88.952 |
| HDMI 像素 | 25.2 | 52.422 | 52.383 |

三者域内检查通过。PPU → 共享 RAM 读地址的最差 setup 为 +15.086 ns，起于 sprite7 的 X 寄存器。主 OAM / 调色板时隙选择到读地址为 +2.149 ns，读输出到行缓冲为 +42.152 ns。时隙选择余量较基线 +4.814 ns 收窄，后续重布线需复查。

全局仍未签核。报告中最差 setup 从 `memory/gowin_bridge/rword_8_s0/Q` 到 CHR RAM 写数据端 DI[3]，为 −30.621 ns。全局负 setup 端点比基线多 10 个，无负 hold 端点。TCK 未约束和时钟关系告警仍在。未对这些路径新增例外。


## 构建与验证方法

下列 19 组专项仿真均通过。在本工作树根目录运行。测试使用 Verilator 5.055 devel，常规测试由 VS 2022 C++ Build Tools 编译，NROM 启动脚本使用 Git Bash 与 MinGW。共享 RAM 用例引用 Gowin 的 `gw1n/prim_sim.v`。测试未覆盖全部 `test.ps1` 项目。

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
foreach ($name in @('ppu_unit_core','sprite_dma','nes4k_hyperram_dma_integration',
    'hyperram_oam_dma','ppu_sprite_pipeline','ppu_top_sprite','ppu_oam_palette',
    'ppu_sprite_frame_count','ppu_sprite_window_probe','ppu_sprite0_reanchor',
    'ppu_overflow_reanchor','apu_rom','hdmi_ecp5','simple2x_scaler',
    'frame_reanchor_end_to_end')) {
    powershell -ExecutionPolicy Bypass -File "$tests\run_${name}_tb.ps1"
    if ($LASTEXITCODE) { throw $name }
}
powershell -ExecutionPolicy Bypass -File "$tests\run_nes4k_hyperram_dma_integration_tb.ps1" -NoDmc
powershell -ExecutionPolicy Bypass -File "$tests\run_hyperram_oam_dma_tb.ps1" -NoDmc
powershell -ExecutionPolicy Bypass -File "$tests\run_nrom_prg_start_tb.ps1" -SharedPPU
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1" -CompareBaseline
```

- 新增的精灵对照遍历 256 个 X 值和全部 8 个槽，逐点检查透明区、两位图案、调色板、优先级、Sprite 0 标志以及 CE / enable 暂停。初次测试中激励的八位条件触发 Verilator WIDTHTRUNC，改成显式位掩码与非零比较后重跑通过，未降低告警级别。
- CPU / DMA 集成测试增加独立的旧地址锁存模型。在默认和关闭 DMC 两种配置下，中断一次在途请求并重启。随后 256 字节的页搬运各使用 64 次 32 位整字读取，256 次 $2004 写入和 CPU 逐字节回读一致。单独的变延迟测试覆盖奇、偶相位 ACK。两类仿真的内存模型不同，不能把变延迟测试中的按字节请求数当成实际缓存命中率。
- HDMI 使用发送器的真实计数输出，和按 V3.1.25 公式独立运行的 VGA 计数器对照 840,000 个像素时钟，检查行预取、相位推进、帧释放、末个可见点和 RGB 寄存值。另用原有 V3.1.20 对照检查三路 TMDS 和 399 个音频样本包。两项检查分别验证坐标和编码，未采集实板信号。
- Simple2x 检查 256 个写地址和全部 640 个输出列。帧重锚用例沿用原坐标模型，验证帧事件跨域、前两行预取与重复显示。调色板对照覆盖 93,836 拍、1,710 个精灵像素和 424 次并行写。
- 共享存储 NROM 启动测试在 PRG 等待计数 0、7、30 下均完成 $2004 和 $2007 读回。四通道混音对照覆盖 2,356 组，并在写入二级 OAM 时连续比较 35,000 个 APU 样本。精灵流水、帧计数、窗口探针、Sprite 0 命中及溢出重锚检查通过。

两次 DMA 集成运行都产生 5,514 行 CSV（含表头）。含独立地址寄存器的默认配置和复用地址的四通道配置中，请求、ACK 和 CPU / DMA 消费事件的文件 SHA256 一致，均为 `3DA23034A095C85BB0C3B53615834D6F2D74A07C0645E70E7689E3E27CF2E0E9`。此用例没有主动触发 DMC。

## 位流

E 连续两次布局布线的资源、域内 Fmax 和全局违例计数一致。784 行位流仅第 19 行生成时间注释不同。实板验收应使用下表的复建文件。

| 位置 | SHA256 |
|---|---|
| `build/E/NES4K.fs` | `E89A7FE562A11BB8ED58A14C4BC64678AF63B5E400A06A9550F85F894030918D` |
| `build/final/NES4K.fs` 和 `NES_TangNano4K/NES/fpganes_4k/impl/pnr/NES4K.fs` | `987CBB374B9ADB6152835A874F17264150CBF3A3598AA1868BAE365ECD8A91E9` |

## 2026-12-24 · 无头实板验证

提交 `ce41dd7`，使用上表的 E 复建位流。FT2CH 通道 0、2.5 MHz 扫描发现一颗 GW1NSR-4C（ID `0x0100981B`）。Gowin Programmer 操作 4 写入易失 SRAM 并回读，均达到 100%，报告 `Verify success`。User Code `0x0000B532` 与位流头一致，Status Code `0x0003B020`。未写 Flash。

沿用 V3.1.25 实测的 `pig.NES`（24,592 字节，SHA256 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`）。由 `dist/V3.1.20/load_rom_user1.py` 直接读取 iNES，通道 0，标称 TCK 1 MHz。HOLD、WRITE、READBACK、RESUME 的 USER2 依次为 `0x10`、`0x30`、`0x10`、`0x00`。18,434 个 32 位字（73,736 字节）全量回读一致，加载用时 4.362 秒，CPU 暂停已解除。

日志为 `build/scan_v3.1.26.log`、`build/program_v3.1.26.log`、`build/pig_v3.1.26.log`。本次检查覆盖 SRAM 配置、ROM 读写与解除暂停，尚未确认画面、音频、手柄或持续执行情况。
