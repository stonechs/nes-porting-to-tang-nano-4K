# V3.1.37 整机 ALU 优化

## 目标和基线

2026-12-25，基于本地主线 V3.1.36（`401385ef1e184df685623166f30412f9466f0b41`），在 `exp/nes3137-alu` 独立工作树比较。目标是减少各层级 ALU，同时控制整机 Logic、CLS 和寄存器。未改时钟、约束、CPU 微码、HyperRAM 或 JTAG，保留 HDMI 音频及四通道 APU，DMC 仍关闭。

## 布线结果

Gowin V1.9.11.03 Education，GW1NSR-LV4CQN48PC6/I5。基线取主线现有同配置报告，七组实验分别执行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1`。工作目录为各自的 `NES_TangNano4K`。表中 Logic = LUT + ALU，各组 ROM16 均为 0，BSRAM 均为 9/10。

| 实现 | LUT | ALU | Logic | FF | CLS |
|---|---:|---:|---:|---:|---:|
| V3.1.36 | 2697 | 184 | 2881 | 1676 | 1971 |
| video，复用 PPU 列号和启动 LFSR | 2706 | 167 | 2873 | 1667 | 1966 |
| audio，增加两组音量组合查表 | 2725 | 148 | 2873 | 1667 | 1965 |
| combined，增加 INC/DEC、PPUDATA 和 HDMI 分段计数 | 2703 | 115 | 2818 | 1667 | 1964 |
| split，栈指针和 INC/DEC 逐位翻转，细分 HDMI 和读列计数 | 2732 | 92 | 2824 | 1667 | 1982 |
| toggle，分开 CPU 选择与计算，HDMI 用参数化翻转逻辑 | 2751 | 92 | 2843 | 1667 | 1968 |
| hybrid，恢复 combined 的 CPU | 2765 | 101 | 2866 | 1667 | 1979 |
| **nibble，栈指针按高低半字节更新** | **2700** | **92** | **2792** | **1667** | **1960** |

选用 nibble。整机 ALU 减少 92 个（50%），LUT 增加 3 个，Logic 减少 89 个（3.09%），FF 减少 9 个，CLS 减少 11 个。剩余 1816 个 Logic 和 344 个 CLS。split 曾触发 Verilator UNOPTFLAT，最终实现使用局部函数，无该反馈路径。整机映射会随其他层级变动，不能把相邻实验的 LUT 差值全部归给单一模块。

## 综合层级与具体改动

| 层级 | ALU 变化 | LUT 变化 | 实现和保留项 |
|---|---:|---:|---|
| CPU | 47 → 32 | 477 → 463 | INC/DEC 按低位全 1 或全 0 翻转，SP 低四位溢出或借位才更新高四位。保留 PC 16、寻址 8、加减 8 |
| PPU | 24 → 9 | 640 → 629 | 非渲染期 $2007 按 X、Y、名称表、细 Y 分段进位。保留精灵行坐标减法 |
| APU | 24 → 11 | 309 → 309 | 原始音量直接索引预计算表，保留扫频加法 |
| 共享 OAM、译码和混音 | 16 → 16 | 25 → 25 | 保留两项 16 位 PCM 求和，维持输出精度和提交相位 |
| HDMI | 25 → 12 | 410 → 422 | 行列按低位进位翻转，封包计数按 3+2 位分段。保留三路 TMDS 的直流平衡累加 |
| Simple2x | 15 → 0 | 19 → 27 | 直接使用 PPU dot 0..255 写入，消隐期禁止写入。读列分成两个 4 位段，保持 3+2 像素重复顺序 |
| 顶层自身 | 7 → 0 | 102 → 103 | 启动等待采用 8 位 XNOR LFSR，初值 0，反馈掩码 B8，前进 239 次到 0D，第 240 个 last_visible 置位 boot_ready |

综合报告 `NES4K_syn_rsc.xml` 的 T_Alu 为 158 → 80。布线报告 `NES4K.rpt.txt` 为 184 → 92。两阶段差额分别为 26 和 12，报告未给出逐模块对应，未强行分配。HDMI 综合层级净省 1 个 Logic，Simple2x 净省 7 个，均包含 LUT 换 ALU 的成本。

### 共享 SDPB 地址

使用原有 1024 × 16 位 SDPB。下表为四声道时隙配置下的字地址。端口 A 仍只能写次级 OAM，端口 B 仍在两个时隙读取，未引入新时钟或额外周期。

| 字地址 | 用途 |
|---|---|
| 0..127、160..255 | 空闲 |
| 128..159 | 次级 OAM |
| 256..511 | CPU 操作码译码 |
| 512..767 | {Triangle, Noise}，按 3×Triangle + 2×Noise 预计算 |
| 768..1023 | {Pulse 1, Pulse 2}，按 Pulse 1 + Pulse 2 预计算 |

`pair_row` 只在展开时从旧表生成初始化常量。原有三个 PPU 点依次读取操作码、Pulse、Triangle/Noise，第三点提交两项之和。未定义 `NES_4K_AUDIO_SLOTS` 时沿用原始 7 位 TND 寻址。4K 模式使用新增的第 10 位字地址，建议上板重点复核音量和连续播放。

## 时序和交付范围

| 同域 Fmax（MHz） | 目标 | V3.1.36 | V3.1.37 |
|---|---:|---:|---:|
| HDMI 像素 | 25.200 | 58.142 | 52.253 |
| HyperRAM 用户 | 75.000 | 75.989 | 81.008 |
| PPU | 5.357 | 10.825 | 12.165 |
| CPU RAM | 5.357 | 29.374 | 34.489 |
| 共享 SDPB | 10.714 | 52.689 | 50.514 |

以上同域 Fmax 达标。全局 STA 中 setup 违例端点 265 → 277，hold 1 → 0，未完成全局时序签核。没有新增时序例外。工作树内位流为 `NES/fpganes_4k/impl/pnr/NES4K.fs`，SHA256 为 `DB7D32B8F66E53B38CBB3F72C1114FE127D1B265D6B6BC55C0BA10A8102E0B29`。七组报告和 RTL 差异保存在本地 `NES/fpganes_4k/impl/alu37/<方案名>/`，未纳入发布目录。尚未上板。

## 仿真

在当时的 `NES/fpganes_4k/tests` 目录下（测试迁移后为 `tests`）用 `powershell -NoProfile -ExecutionPolicy Bypass -File .\<脚本>` 分别执行下表各项。共享启动用本机 WinLibs x64 GCC 16.2.0 运行库优先的进程 PATH。其余按脚本使用 Icarus 或 Verilator 与 MSVC。日志位于 `impl/alu37/tests`。本轮为专项回归，未运行全部 `test.ps1`。

| 脚本 | 通过内容 |
|---|---|
| `run_cpu_pc_equivalence_tb.ps1` | INC/DEC 的 512 组输入及标志，PC 20 万拍对照 |
| `run_nestest_cpu_tb.ps1` | 5003 条轨迹，覆盖 149/151 种官方编码，两个自检字节均为零 |
| `run_cpu_stress_tb.ps1` | RAM 写读各 2048 次，57905 个 CPU 有效周期，最大等待 7 拍，结果 A5 |
| `run_ppu_ppudata_stress_tb.ps1` | +1、+32 分别遍历全部 32768 个内部地址，14 种起始偏移各验证 2072 笔 PPUDATA 事务 |
| `run_ppu_nametable_falling_edge_tb.ps1` | 2048 次写，1906 次 tile、1905 次属性读取 |
| `run_simple2x_scaler_tb.ps1` | 256 列写入、消隐保护及 640 个输出像素的源地址 |
| `run_frame_reanchor_end_to_end_tb.ps1` | HDMI 帧事件跨域、预渲染重锚、首行预取 |
| `run_apu_slots_tb.ps1` | Gowin 原语实际读出 512 项与原表比较，10 万拍四通道、状态、IRQ、混音 PCM 对照 |
| `run_apu_rom_tb.ps1` | 非时隙分支混音和 OAM，35000 个动态样本 |
| `run_hdmi_ecp5_tb.ps1 -CompareBaseline` | 对照 V3.1.20 的 84 万像素、三路 TMDS 和 399 个音频采样包，核对 48 kHz 与帧事件 |
| `run_nrom_prg_start_tb.ps1 -SharedPPU` | 等待 0、7、30 拍的共享内存启动 |

另用软件枚举核对启动 LFSR 的前 240 个状态互不重复，未实测上电等待时间。 补充的栈指针单测在 Icarus 中受原 CPU 文件 AXCarry 前向引用影响，改用 Verilator 编译同一份 RTL，通过 4 种 LoadSP × 256 个初值的 1024 组验证。该临时测试台、脚本和日志在本地 `impl/alu37/tests/sp_check.sv`、`run_sp_check.ps1` 与 `sp_verilator.log`。
