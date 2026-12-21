# Tang Nano 4K NES 的 HyperRAM 简化与时钟适配方案

日期 2026-12-20。基于当前 V2.0.8 工程源码和 `3party` 中的 OpenMBMC 快照。前七节记录历史设计评审。最新 96.429 MHz 实验见末节，正式版本保持不变。

## 1. 目标

优先评估 OpenMBMC 的单次 32 位读写，用更小的控制器替代 Gowin HyperRAM IP 和 16 B 突发适配。NES 每次通常只需要一个 PRG 字节；是否取消 CPU PRG 字缓存，由无缓存时的首字延迟和 DMA 验证决定。

此前 GW1NSR-4C 独立综合得到 Gowin IP 811 LUT、30 ALU、729 REG，OpenMBMC 244 LUT、15 ALU、114 REG。两者功能和时钟条件不同。新控制器、适配、IO 和时钟逻辑合并后的资源与时序仍需综合及布局布线确认。详见 [开源方案评估](../../3party/README.md)。

## 2. 当前路径

- Gowin PHY 配置为 150 MHz，IP 输出约 75 MHz 用户时钟。
- `clk_system` 从用户时钟 ÷4 得到 18.75 MHz。
- `NESClockGen` 从 75 MHz ÷14 得到 5.357143 MHz PPU 时钟。CPU 每三个 PPU 上升沿推进一次，约 1.785714 MHz。
- [内存控制器](../NES/fpganes/src/NES4KMemoryController.v) 按 16 B 对齐发起突发，在四个 32 位返回字中选择目标字节和目标字。写入通过字节掩码保护其他字节。
- [NES 核心](../NES/fpganes/src/nes.v) 的 32 位 PRG 字缓存仍启用，含 20 位标签和 4 位字节有效标志。顶层设置 `USE_CPU_PRG_WORD_CACHE(1)`。

CPU 周期约 560 ns。当前逻辑在 PPU 相位 #0 发起请求，在 #2 推进 CPU，正常读取可用窗口约 373 ns。实际预算还需扣除请求传递、数据建立及握手余量。CPU 有等待控制，DMA 也需单独检查。

## 3. 建议时钟树

以连续 150 MHz PLL 输出作为基准。OpenMBMC 的 `hyper_clock` 接该时钟，源码通过状态序列生成外部 CK，稳态约为内部时钟 ÷4。

| 信号 | 来源 | 标称频率 |
|---|---|---:|
| `hyper_clock` | PLL | 150 MHz |
| HyperRAM CK | OpenMBMC 输出，事务期间运行 | 37.5 MHz |
| `user_clk_75` | PLL 输出 ÷2 | 75 MHz |
| `clk_system` | `user_clk_75` ÷4 | 18.75 MHz |
| `clk_nes` / PPU | `user_clk_75` ÷14 | 5.357143 MHz |
| CPU 推进节拍 | 每三个 PPU 上升沿 | 1.785714 MHz |

```text
PLL 150 MHz
 ├─ OpenMBMC hyper_clock → 事务期间 CK 37.5 MHz
 └─ ÷2 → 连续 75 MHz
         ├─ ÷4  → clk_system 18.75 MHz
         └─ ÷14 → clk_nes 5.357143 MHz
```

HyperRAM 引脚 CK 会随事务启停，不能作为 NES 的连续时钟源。保留 75 MHz 中间时钟可复用现有分频方式和 PPU 约 50% 占空比。也可从 150 MHz 直接 ÷8、÷28，但需重新核对相位和复位释放。若从 37.5 MHz ÷7 生成 PPU，单边沿计数会产生 3:4 占空比，需特别检查名称表下降沿路径。

建议先考察 `avl_clock=75 MHz`、`hyper_clock=150 MHz`，并保持 NES 原有频率。OpenMBMC 内部有两个时钟域及直接交换的状态和数据，必须检查其跨域实现；该组合尚未验证。也可比较两者同为 150 MHz 的方案，需检查同沿行为、逻辑时序和吞吐。

## 4. 单次读写适配

OpenMBMC 提供 32 位读写、字节使能和等待请求接口。建议新增薄适配层，保留 NES 现有 `REQ/ACK` 语义。

1. 捕获请求、字节地址、写数据和读写方向。等待事务完成前保持请求负载稳定。
2. 将字节地址按 4 B 对齐，转换为 OpenMBMC 的 32 位字地址。默认 `G_ADDRBITS=23` 时，其非 `BYTEADDR` 端口宽 21 位。当前 NES 地址宽 22 位，扩展和映射须核对。
3. 读取一个 32 位字，从 `addr[1:0]` 选择字节。写入时将字节放入对应数据通道，只使能该通道。核对字节顺序以及 OpenMBMC 高有效 `byteenable` 与现有低有效掩码的差异。
4. 捕获完成和读数据后产生 ACK，保持到 NES 撤销 REQ，再清除 ACK。明确请求、完成的同步方式，避免重复执行写入或将旧 ACK 当成新事务。
5. JTAG PRG 加载和回读共用该接口。现有每次写入一个字节，可先维持此行为；加载速度可另行评估。

删除现有 16 B 对齐、四拍计数、逐拍掩码与固定突发间隔前，确认新控制器满足器件的片选高电平间隔、最长低电平时间和刷新要求。CHR、名称表和 CPU 工作 RAM 仍使用片内 RAM，保持原有访问路径。

## 5. 延迟与缓存

OpenMBMC 状态序列中，读事务从片选阶段到结束约需 32～44 个 `hyper_clock` 周期，取决于延迟分支。150 MHz 下约 213～293 ns。此为源码估算，尚未包含请求进入、总线完成及返回同步的额外时间，也未验证读采样正确性。

对约 373 ns 的正常 CPU 窗口，理论余量约 80～160 ns。连续请求还可能遇到前一笔事务的结束和恢复时间。必须统计最坏延迟及错过 CPU 提交相位的次数。

建议先保留 `USE_CPU_PRG_WORD_CACHE(1)` 完成协议验证，再用 `0` 测试无缓存。若 CPU 和 DMA 在最坏场景均满足要求，可考虑删除缓存数据、标签、有效位及命中选路。缓存与 HyperRAM 突发独立，可分别关闭。

## 6. 时钟与 IO 约束

- 约束 150 MHz 主时钟及 75、18.75、5.357143 MHz 分频时钟，核对工具识别的生成时钟、相位和上升/下降沿关系。
- 检查 `hyper_clock` 上升沿控制、下降沿 DQ 采样，以及 `avl_clock` 与 `hyper_clock` 间的请求、完成和数据通路。跨域信号需有明确握手及稳定窗口，不能直接屏蔽时序路径。
- 按板载 HyperRAM 型号核对 CK 相位、DQ/RWDS 建立保持、三态切换、复位和初始化。先用分离的 IO 信号连接 Gowin 4K 的实际 IO 原语或顶层三态。
- `G_TVCS` 以内部时钟计数，频率变化时按器件手册重算。若要求等待 150 µs，150 MHz 对应约 22500 周期。更高频率还需核对 16 位计数器范围。
- 独立综合尚未证明 150 MHz 内部时序或板级 IO 时序成立。需重点查看下降沿采样的半周期路径及 IO 延迟。

## 7. 验证顺序

1. 对 OpenMBMC 建立 HyperRAM 器件模型，验证初始化、读写、四个字节通道、固定/可变延迟和连续请求。
2. 验证适配层的 REQ/ACK、复位中断、背靠背请求及跨时钟数据稳定性。
3. 接入 NES，分别开启和关闭 PRG 缓存，统计首个 CPU 提交机会、等待次数、OAM/DMC DMA 和 JTAG 全量回读。
4. 综合、布局布线并检查资源、150 MHz 路径、下降沿与 IO 约束。时序未签核时继续定位具体路径。
5. 使用易失 SRAM 下载测试位流，检查 Mario、pig、balloon 的画面和操作。验证通过后再决定正式合入及版本递增。

## 参考

- [OpenMBMC 本地源码](../../3party/OpenMBMC/ip_repo/src/openmbmc.v)
- [OpenMBMC 上游说明](https://github.com/micro-FPGA/OpenMBMC/wiki)
- [现有时钟生成](../NES/fpganes/src/NESClockGen.v)
- [现有资源与时序报告](resource_timing_features_V2.0.8.md)


## 96.429 MHz LiteX PHY 实验（2026-12-20）

本节记录实验分支的实际实现和测量。前述 OpenMBMC 与 150 MHz 方案保留为历史方案。当前实验强制使用 96.428571 MHz PHY 输入时钟。

### 时钟规划

| 时钟 | 来源 | 频率 | 用途 |
|---|---|---:|---|
| 板载时钟 | 27 MHz 晶振 | 27 MHz | PLL、显示参考 |
| clk_hyperram_ref / clk_dram | 27 × 25 / 7 | 96.428571 MHz | LiteX sys2x / PHY |
| clk_system / LiteX sys | PHY / 2 | 48.214286 MHz | Wishbone、NES 内存控制、片内 RAM |
| HyperRAM CK | LiteX 2:1 PHY 再分频 | 24.107143 MHz | 外部器件 CK，双沿传输 |
| PPU | PHY / 18 | 5.357143 MHz | NES 像素处理 |
| CPU 节拍 | 每三个 PPU 周期 | 1.785714 MHz | NES CPU 推进 |
| 显示像素 / 串行 | 27 MHz / 135 MHz | 27 / 135 MHz | 原显示通路 |

PHY 时钟与器件 CK 不同。此实现使用 LiteX 原生 2:1 SDR PHY，外部 CK 为 24.107 MHz。PPU 下降沿名称表访问保持原结构。CHR 写入提交延迟调整为五个 system 周期，约 103.7 ns。显示帧同步结构保留。

### 接口与假设

- LiteX HyperRAM 使用 x8、32 位 Wishbone、非突发、固定 latency=7。NES 字节请求按 4 字节边界转换，写入用字节选择，读出选择对应字节。
- 桥接保持请求负载稳定，双级同步 REQ，ACK 保持到 REQ 撤销，待底层 ACK 清除后接收下一笔。CHR、名称表和 CPU 2 KB 工作 RAM 仍在片内。
- 复位后保持器件复位约 207 µs，再等待约 207 µs。初始化完成信号来自计数器，尚未读取器件 ID 或核实配置寄存器。固定延迟配置必须与实际器件上电状态核对。
- 生成文件为 `NES/fpganes/src/litex_hyperram_core.v`，桥接为 `NES/fpganes/src/NES4KLiteXHyperRAM.v`。可用 `tools/generate_litex_hyperram.py --litex-root <LiteX源码根目录>` 重新生成，需要 Python、Migen 和 LiteX。上游源码 hyperbus.py SHA256 见下方记录。
- 本地 LiteX hyperbus.py SHA256 为 `4ec15ed751993d827c7179393a4c8d09b2ffb0c24f140bde2cbba1c66b5c4193`。上游许可见 `third_party/licenses/LiteX-BSD-2-Clause.txt`。

### 验证结果

Verilator 5.055 数字仿真通过字节通道读写、覆盖写、ACK 保持与清除以及 PPU 分频周期。4K 专项回归全部通过。模型为理想数字器件，未覆盖真实 IO 延迟、刷新、器件配置和板级信号完整性。

桥接测试观测到读 ACK 为 54 个 system 周期，约 1120 ns；写 ACK 为 36～40 周期，约 747～830 ns。写 ACK 不保证物理写入已结束。CPU 名义周期约 560 ns，正常请求到提交窗口约 373 ns，读延迟超过该窗口。现有 NES 握手会等待 HyperRAM，实际 CPU 停顿次数和游戏运行速度仍需整机仿真与实板验证。

Gowin EDA V1.9.11.03 Education 完成综合、布局布线和位流生成。逻辑 3534/4608，寄存器 2266，BSRAM 9/10。布局布线后时序报告如下。

| 时钟 | 目标 | 工具报告 Fmax | Setup TNS | Setup 端点 |
|---|---:|---:|---:|---:|
| clk_hyperram_ref | 96.429 MHz | 82.518 MHz | −14.339 ns | 26 |
| clk_system | 48.214 MHz | 26.403 MHz | −503.522 ns | 37 |
| clk_nes_ppu | 5.357 MHz | 14.834 MHz | 见报告 | 见报告 |

全局报告 906 个 setup、0 个 hold 违例端点，包含跨时钟路径。报告中可见 PPU sprite 坐标到 system 按键寄存器、JTAG mapper 标志到 PPU 寄存器等跨域路径。工具仍提示 TCK 未约束和时钟关系警告。Fmax 汇总含相关跨时钟检查，不能据此认定所有违例都是 PHY 内部逻辑。

**当前未完成 96.429 MHz 时序签核，位流尚未上板验证。** 下一步分离同域及跨域路径，核对异步握手、生成时钟和输入输出时序，优化真实关键路径，再重新综合。不得通过扩大时序例外掩盖未验证的路径。通过后使用 SRAM 下载，并以真实 ROM 验证读写和画面。

### 复现

在实验工作树根目录执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\NES\fpganes_4k\tests\run_litex_hyperram_bridge_tb.ps1` 和 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1`。仿真脚本使用本机 OSS CAD Suite 的 Verilator、C++ 编译器和 Git Bash。布线报告位于 `NES/fpganes_4k/impl/pnr/NES4K_tr_content.html`。生成位流位于同目录的 `NES4K.fs`，仅供实验。


### 96.429 / 48.214 MHz 定向时序报告

2026-12-20 重新布线。SDC 增加 PHY、system 同域及双向跨域报告，另按 LiteX 桥接层的 D、CE、Q 引脚报告。仅增加报告范围，未增加时序例外。

| 范围 | 最差 setup slack | 路径 |
|---|---:|---|
| PHY 同域 | −1.748 ns | LiteX syncfifo consume → storage CE |
| 整机 system 同域 | −17.133 ns | JTAG mapper_flags → CHR BSRAM DI |
| system → PHY | −5.975 ns | 桥接 init_count → PPU 分频寄存器 RESET |
| PHY → system | +4.319 ns | LiteX 接收存储 → 数据转换寄存器 |
| system → LiteX 桥接 D | +6.307 ns | core_pending_read → rdata |
| system → LiteX 桥接 CE | +6.889 ns | core_cycles → rword CE |
| LiteX 桥接 Q → system | −12.545 ns | rdata → CHR BSRAM DI |

桥接输入 D、CE 的报告包含从 system 发出的路径，桥接输出报告包含到 system 外部逻辑的路径。桥接内部这些 D、CE 路径在 48.214 MHz 下有正余量，输出到整机的路径仍有违例。需进一步检查 CHR 写入有效窗口与数据路径，以及复位释放的跨域关系。PHY 时钟组 Fmax 82.518 MHz，整机 system 时钟组 Fmax 26.403 MHz。HyperRAM 引脚时序及真实器件仍未签核。

完整路径见 `NES/fpganes_4k/impl/pnr/NES4K_tr_content.html` 的 Setup Paths Table[4] 至 [10]。


### HyperRAM 区域布局实验

在 `NES_TN4K_V1_0_120.cst` 中以 `GROUP hr_litex = { "memory/litex_bridge/*" };` 和 `GRP_LOC hr_litex R[10:18]C[5:32];` 将 LiteX 核及字节桥接逻辑限制在同一区域。HyperRAM 板级引脚保留原有 IO_LOC。区域位于芯片底部附近，允许其他逻辑共享。此约束控制放置范围，布线仍由 Gowin 完成。

| 布局 | PHY Fmax | PHY 最差 setup | system Fmax |
|---|---:|---:|---:|
| 无区域 | 82.518 MHz | −1.748 ns | 26.403 MHz |
| R[10:18]C[5:32] | 88.564 MHz | −0.921 ns | 24.835 MHz |
| R[13:18]C[5:30] | 74.934 MHz | −2.975 ns | 25.078 MHz |

已用单格区域测试验证分组被工具识别，工具对无法容纳的实例报告 CT1094、CT1083、CT1023。正式保留较宽区域，最终构建无 CT 约束警告。较宽区域改善 PHY，整机 system 时序退化。PHY 仍未达到 96.429 MHz，器件 IO 时序尚未签核。后续可针对 FIFO 控制路径优化，并检查寄存器能否合法打包到 IO 单元。

依据 [Gowin 物理约束手册 SUG935](https://cdn.gowinsemi.com.cn/SUG935E.pdf) 的 A.4 分组约束语法。

### 75 / 37.5 MHz 方案

2026-12-20，选定 PHY 75 MHz，系统 37.5 MHz。PLL 从 27 MHz 通过 25/9 倍频得到 75 MHz。LiteX 2:1 PHY 的器件 CK 为 18.75 MHz。PPU 从系统时钟整数 14 分频得到 5.357143 MHz，CPU 再除以 3 得到 1.785714 MHz。PPU 与 NTSC 标称 5.369318 MHz 相差约 −0.227%。

CHR 写入提交窗口改为 4 个系统周期，约 106.67 ns。HyperRAM 复位保持和释放等待各为 7500 个系统周期，约 200 µs。保留既有区域布局和时序例外。

Gowin 布线后逻辑 3503/4608，寄存器 2265，BSRAM 9/10。PHY 时钟组 Fmax 93.556 MHz，同域最差 setup slack +2.645 ns。系统时钟组 Fmax 26.226 MHz，低于 37.5 MHz 目标。系统组 setup TNS −266.939 ns，37 个违例端点，包含相关跨域路径。系统同域最差路径为 JTAG mapper_flags 到 CHR BSRAM DI，slack −11.463 ns；桥接输出到 CHR DI 为 −4.186 ns。系统到 PHY 的复位相关路径为 −2.778 ns。仍有 TCK 未约束和时钟关系警告。

此结果尚未完成时序签核。PHY 时钟组达标不能证明 HyperRAM 引脚时序或实板功能。位流仅供实验，未上板验证。

75 MHz 方案的 `NES_TangNano4K/test.ps1` 全部通过。桥接数字仿真读 ACK 为 54 个系统周期，约 1440 ns，写 ACK 为 36～40 周期，约 960～1067 ns。写 ACK 不表示物理写入结束。读延迟超过 CPU 的名义周期，实际停顿和游戏速度仍需验证。

### 75 MHz，latency=3 固定双倍延迟

生成脚本改为 `latency=3, latency_mode="fixed"`，使用相同 SHA256 的 LiteX hyperbus.py 重新生成 RTL。生成的 `core_latency` 初始值为 3。器件数字模型的等待边沿改为 `4*HYPER_LATENCY+4`，即 16 个 CK 边沿。

Verilator 数字仿真中，请求上升沿到 NES ACK 的读延迟约 1000.05 ns，写延迟约 520.03～626.70 ns。按系统下降沿轮询分别显示读 38 拍、写 20～24 拍。读比 latency=7 的约 1426.74 ns 减少 426.69 ns。模型覆盖字节通道、覆盖写和握手，未模拟刷新或模拟电气时序。写 ACK 可能先于物理写入结束。

目前桥接层只执行复位和等待，没有写器件配置寄存器。上板前须核对 HyperRAM 的延迟及固定模式配置与控制器一致。此前的综合和布线数据对应 latency=7，本次尚未重新综合。
