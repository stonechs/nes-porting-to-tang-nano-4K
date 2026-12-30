# V3.1.39 CPU 纯 LUT 微码和加减法器优化

## 选择与边界

2026-12-25，本地 12:49（UTC−05:00）开始，在 V3.1.38（`a99192ca15c0a48f7b89de9e5ac9e6e886045d2a`）上比较 32 个实现。保留 `prune-weighted-overlap_native`。该组合的 CPU LUT 最少，整机 Logic 和 CLS 同时下降。另一个组合的整机 Logic 低至 2809，但 CPU 为 455 LUT，CLS 为 1981。此次优先减少 CPU 的 LUT，并兼顾布线后的可用空间。

纯 LUT 指 L+A 控制译码。沿用 4K 已有 B 表 16 位共享 SDPB 读取和 3 位本地译码。没有新增 BSRAM、复用新时隙或改动 APU、PPU、HyperRAM、指令周期、CPU 使能、时钟及约束。压缩序列存入共享 RAM 的方案留作备选。

## 实现

1. [生成器](../tools/generate_microcode_joint_lut.py)允许多个控制字命中。控制字 w 在目标值 v 等于 w 时必须命中，在 `w & ~v != 0` 时禁止命中，其余组合允许重叠。这样，每个被额外置位的中间项只贡献 v 已经需要的位。不可达的 933 个 L+A 地址仍按原掩码化简，B 对全部 256 个操作码保持精确。
2. 代价以一个 LUT4 容纳 4 个输入、后续每级每个 LUT 可再合并 3 个输入估算。保留既有乘积项复用偏好。对每个控制输出逐一试删 OR 输入，只有剩余项在全部要求地址上完全一致才删除。生成时再次检查每个最终控制位。41 个控制字保留，共享乘积项从 207 降到 193，19 个 L+A 输出的 OR 输入总数从 156 降到 130。生成文件见 [MicroCode.v](../NES/fpganes/src/MicroCode.v)。
3. [MyAddSub](../NES/fpganes/src/cpu.v) 在 `NES_4K_TRIM` 下用 8 个 Gowin ALU 模式 2 串接，I3 选择加减，最低进位接 CI。减法保持 A + ~B + CI，最高进位表示无借位。其他构建使用原有算术表达式。保留独立 INC/DEC，使 DCP 和 ISC 可以在同一微操作中产生中间值和最终结果。4K 仿真若启用该宏，需要加入 Gowin 的 gw1n/prim_sim.v。

## 资源和时序

器件 GW1NSR-LV4CQN48PC6/I5，Gowin V1.9.11.03 Education。CPU 使用综合层级报告 `NES4K_syn_rsc.xml` 的子树合计。整机使用 PNR 报告 `NES4K.rpt.txt`。各层级会随整机映射变化，不能把相邻构建的差值全部归因于单个算术表达式。

| 项目 | V3.1.38 | V3.1.39 | 变化 |
|---|---:|---:|---:|
| CPU 本层 LUT | 121 | 124 | +3 |
| micro2 LUT | 160 | 129 | −31 |
| new_alu 含 addsub LUT | 111 | 111 | 0 |
| addgen LUT | 57 | 59 | +2 |
| PC LUT | 24 | 24 | 0 |
| CPU 总 LUT | 473 | 447 | −26，−5.50% |
| CPU ALU / FF | 32 / 117 | 32 / 117 | 0 |
| 整机 LUT / ALU | 2729 / 111 | 2704 / 111 | −25 / 0 |
| 整机 Logic | 2840 | 2815 | −25 |
| 整机 CLS | 1973 | 1956 | −17 |
| 整机 FF / BSRAM | 1667 / 9 | 1667 / 9 | 0 |

单看 addsub 的层级，LUT 从 43 变为 0，但父层 new_alu 本层从 68 变为 111。完整 ALU 子树的 LUT 总数不变。实际节省主要来自微码。总线独热化、地址递增分段、逻辑运算改写未带来更好的综合结果。未将 INC/DEC 和主加减器分时复用。DCP 和 ISC 要求同一微操作先产生增减结果，再比较或相减，外存操作数也可能到提交前才有效。分时复用需要先证明操作数到达时间和所有等待路径上的周期等价。本轮没有重排 CPU 提交边界。没有达到前期设想的 CPU LUT 降低 20%～25%。

例如，展开值 `0x04a84` 置位的每一位都包含在 `0x64a84` 中。当前者在后者对应地址也命中时，OR 结果仍为 `0x64a84`。本版输出 Q[9] 从 `u2 | u5 | u24 | u38` 缩减到 `u2 | u5 | u24`。该变化由全表检查保护，不能再假定任意时刻只有一条 u 信号有效。

同域 Fmax 为像素 59.562 MHz、HyperRAM 用户 91.229 MHz、PPU 12.137 MHz、CPU RAM 36.081 MHz、共享 RAM 47.179 MHz。CPU 保持每三个 PPU 点一个使能机会，遇到外存等待或 DMA 暂停。全局 STA 从 268 个 setup、0 个 hold 变为 293 个 setup、0 个 hold 违例端点，未完成签核。未增加时序例外。两版 SDC 指定的 setup 路径表中各有 74 条负裕量记录，起点或终点未出现 `nes/cpu/`。其中最差记录从 −21.802 ns 变为 −19.594 ns，本版为 `memory/compact_bridge/rword_10_s0/Q` 到 `memory/ppuram/sp_inst_0/DI[6]`。路径表只列出所选路径，无法据此豁免其余端点或排除 CPU 参与中间组合逻辑。

## 构建与验证

实验分支 `exp/nes3139-cpu` 及辅助 detached 工作树 `nes3139-data` 均以同一提交开始。正式主线和 dist 未改。在 `NES_TangNano4K` 下运行以下命令。

```powershell
New-Item -ItemType Directory -Force NES/fpganes_4k/impl/cpu39 | Out-Null
python tools/generate_microcode_joint_lut.py NES/fpganes/src/MicroCode.v --dont-care --reachable NES/fpganes_4k/impl/cpu39/check.hex
$t = if (Test-Path 'tests/run_cpu_gowin_addsub_tb.ps1') { 'tests' } else { 'NES/fpganes_4k/tests' }
powershell -NoProfile -ExecutionPolicy Bypass -File "$t/run_microcode_joint_tb.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "$t/run_cpu_gowin_addsub_tb.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "$t/run_cpu_regression.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "$t/run_cpu_pc_equivalence_tb.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "$t/run_nrom_prg_start_tb.ps1" -SharedPPU
powershell -NoProfile -ExecutionPolicy Bypass -File "$t/run_compact_hyperram_tb.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1
```

- 最终生成的 RTL 与所选候选逐字节一致，掩码与 V3.1.38 相同。Icarus 微码对照检查了 1115 个可达地址的 38 位值和 933 个其他地址的 B 输出，另在本地副本关闭 don't-care，并用全 1 掩码对照 2048 个地址，均通过。
- [回归入口](../test.ps1)中的加减法专项 `run_cpu_gowin_addsub_tb.ps1` 使用 Gowin 原语库，穷举两个字节、加减和进位的全部 262144 组输入，检查结果、有符号溢出及进位，通过。
- 本地临时测试 `impl/cpu39/diff.ps1` 将 V3.1.38 CPU 配原表译码与本版 CPU 配联合译码逐周期比对，启用 4K 原生加法器。60000 拍包含 12121 拍 CE 暂停，覆盖 256 个 IR、随机复位和中断输入。PC、总线读写方向、地址、有效写数据、寄存器和微码均一致。该独立 CPU 对照不含共享 SDPB 时隙。随机 IR 覆盖不能替代逐条指令的硬件符合性测试。
- CPU regression 通过 5003 条 nestest 轨迹、2048 次 RAM 写和 2048 次回读、189969 个插入等待周期、64 次 DMA 字读取及 256 次 OAM 写入和 CPU 采样。nestest 轨迹覆盖 149/151 个官方编码，两个自检字节为零。
- PC 200000 拍和 INC/DEC 512 组对照通过。共享 PPU 启动在外存等待 0、7、30 拍时均通过。Compact HyperRAM 接口仿真完成 97 读、192 写，正常读取 ACK 为 23 个用户周期。集成仿真核对 71 个 PRG 字和 256 个 DMA 字节，71 笔外存访问未错过首次采样。未修改原有诊断常量输出产生的空敏感列表警告。
- 复建得到相同的层级数字和布线资源。位流 `NES/fpganes_4k/impl/pnr/NES4K.fs` 的 SHA256 为 `5C1F0EDBDC8F2D5A214EB9667949E95C8A19CA9ED525F44A42E04988552E1085`。未运行全量 test.ps1，未上板。

## 候选对照

报告和每组 RTL 副本保留在两个工作树各自的 `NES/fpganes_4k/impl/cpu39/<名称>/`。最终复建见 `best`。下表中 CPU、微码及 ALU 列均为综合 LUT，ALU 列包含整个 new_alu 子树。Logic、CLS、同域 Fmax（MHz）及违例端点数取自整机布局布线及 STA。候选用于面积筛选，最终组合另做专项回归。

| 名称 | 实现 | CPU | 微码 | ALU | Logic | CLS | 用户 | PPU | Setup | Hold |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| V3.1.38 | 基线 | 473 | 160 | 111 | 2840 | 1973 | 78.540 | 11.273 | 268 | 0 |


| best | 最终复建 | 447 | 129 | 111 | 2815 | 1956 | 91.229 | 12.137 | 293 | 0 |
| default | 取指作为缺省项 | 495 | 162 | 135 | 2841 | 1964 | 83.867 | 11.201 | 277 | 0 |
| factor | 分组查表 | 542 | 217 | 112 | 2900 | 1999 | 85.125 | 12.127 | 262 | 0 |
| fields | 按字段分别覆盖 | 511 | 160 | 123 | 2855 | 1989 | 84.161 | 10.572 | 565 | 0 |
| hybrid | 直接输出与控制字混合 | 471 | 148 | 127 | 2827 | 1985 | 99.174 | 11.568 | 532 | 0 |
| overlap | 允许控制字子集重叠 | 486 | 150 | 131 | 2836 | 1958 | 78.912 | 11.459 | 266 | 0 |
| prune-overlap | 重叠后删冗余输入 | 452 | 137 | 107 | 2827 | 1985 | 90.967 | 12.134 | 275 | 0 |
| prune-overlap_bus | 重叠后删冗余输入 + 地址与写数据独热选择 | 467 | 158 | 114 | 2866 | 1971 | 86.554 | 11.760 | 530 | 0 |
| prune-weighted-overlap | 加权重叠后删冗余输入 | 463 | 141 | 121 | 2816 | 1963 | 86.576 | 10.519 | 557 | 0 |
| prune-weighted-overlap_carry | 加权重叠后删冗余输入 + 由进位计算溢出 | 480 | 149 | 131 | 2854 | 1984 | 78.766 | 10.340 | 262 | 0 |
| weighted | 按 LUT4 级数估算代价 | 449 | 148 | 98 | 2856 | 1950 | 79.948 | 10.962 | 525 | 0 |
| weighted-overlap | 加权并允许重叠 | 479 | 139 | 133 | 2837 | 1952 | 89.040 | 11.369 | 264 | 0 |
| weighted-overlap_add | 加权并允许重叠 + 加减操作数条件取反 | 466 | 149 | 118 | 2822 | 1956 | 94.425 | 11.929 | 553 | 0 |
| xor-overlap | 以取指控制字为基准异或后重叠 | 481 | 147 | 133 | 2830 | 1958 | 81.040 | 11.896 | 537 | 0 |
| add | 加减操作数条件取反 | 470 | 165 | 102 | 2829 | 1975 | 85.829 | 11.639 | 272 | 0 |
| addr | 指针前缀进位 | 474 | 156 | 113 | 2858 | 1972 | 78.637 | 11.311 | 292 | 0 |
| alu | ALU 四位逻辑真值表 | 475 | 144 | 131 | 2829 | 1972 | 88.647 | 11.730 | 281 | 0 |
| bus | 地址与写数据独热选择 | 467 | 158 | 96 | 2847 | 1977 | 78.245 | 12.072 | 276 | 0 |
| carry | 由进位计算溢出 | 469 | 155 | 108 | 2811 | 1957 | 85.908 | 10.524 | 278 | 0 |
| dual | 逻辑运算拆为三个互斥项 | 474 | 162 | 110 | 2843 | 1969 | 86.682 | 11.122 | 543 | 0 |
| logic | 按 L 位选择逻辑输出 | 466 | 144 | 116 | 2851 | 1975 | 79.748 | 10.577 | 271 | 0 |
| mux | ALU 输入独热选择 | 478 | 155 | 112 | 2845 | 1974 | 95.686 | 12.003 | 532 | 0 |
| out | 写数据分层选择 | 474 | 152 | 123 | 2861 | 1983 | 75.187 | 11.383 | 263 | 0 |
| overlap_add | 允许控制字子集重叠 + 加减操作数条件取反 | 473 | 147 | 110 | 2844 | 1962 | 89.502 | 11.029 | 265 | 0 |
| overlap_logic | 允许控制字子集重叠 + 按 L 位选择逻辑输出 | 461 | 138 | 120 | 2831 | 1977 | 83.856 | 10.778 | 524 | 0 |
| overlap_native | 允许控制字子集重叠 + Gowin ALU 模式 2 | 472 | 137 | 125 | 2835 | 1964 | 87.933 | 11.668 | 512 | 0 |
| prune-overlap_native | 重叠后删冗余输入 + Gowin ALU 模式 2 | 455 | 132 | 112 | 2809 | 1981 | 80.927 | 11.719 | 554 | 0 |
| prune-weighted-overlap_native | 加权重叠后删冗余输入 + Gowin ALU 模式 2 | 447 | 129 | 111 | 2815 | 1956 | 91.229 | 12.137 | 293 | 0 |
| ptr | 地址递增按半字节分段 | 482 | 161 | 120 | 2845 | 1950 | 84.796 | 11.292 | 539 | 0 |
| weighted-overlap_carry | 加权并允许重叠 + 由进位计算溢出 | 475 | 152 | 113 | 2853 | 1957 | 93.590 | 11.217 | 267 | 0 |
| weighted-overlap_native | 加权并允许重叠 + Gowin ALU 模式 2 | 459 | 142 | 103 | 2824 | 1967 | 80.227 | 12.319 | 546 | 0 |
| weighted_bus | 按 LUT4 级数估算代价 + 地址与写数据独热选择 | 468 | 156 | 103 | 2856 | 1972 | 87.775 | 11.496 | 269 | 0 |
| weighted_carry-out | 按 LUT4 级数估算代价 + 由进位计算溢出、写数据分层选择 | 469 | 157 | 109 | 2828 | 1963 | 74.840 | 11.465 | 265 | 0 |
