# V3.1.32 6502 控制字共享优化

## 目标和基线

2026-12-24 17:18（本地）。在独立分支 `exp/nes3132-cpu` 上，以正式 V3.1.31（`d1dd7f41cb0fc9884ca1993b5b16e95186ffb722`）为基线。目标是保持接口、周期、功能和 9 块 BSRAM 用量，将完整 CPU 的 LUT 至少减少 10%。使用相同的 GW1NSR-LV4CQN48PC6/I5、Gowin EDA V1.9.11.03 Education、4K 顶层、宏和约束重建两版。

## 实现

原生成器直接为 L+A 的 19 个控制位各自寻找逻辑表达式，多位同时有效的微操作会重复译码。[生成器](../tools/generate_microcode_joint_lut.py) 现在按展开后的 `{StateCtrl, AddrBus, R}` 去重，得到 41 个控制字。每个可达的操作码与状态组合只命中一个控制字。将需要置位的控制字命中信号按位做或运算，得到原来的控制输出。例如第 13 位只需一个命中信号，第 10 位由两个命中信号相或得到。

[生成的 RTL](../NES/fpganes/src/MicroCode.v) 中这 41 条信号均为组合逻辑。寄存边界、复位、CE、下一状态方程和 CPU 总线时序不变。B 表仍对全部 256 个操作码精确，4K 配置继续通过共享 SDPB 读取其中 16 位。没有增加 BSRAM 或修改 ALU、时钟、缓存及音视频功能。

## 资源测量

使用 `NES4K_syn_rsc.xml` 的 `nes.cpu` 子树。第一行只算本层，其他子模块各自包含后代，避免重复计算。

| 综合层级 | 基线 LUT | 新 LUT | 差值 |
|---|---:|---:|---:|
| CPU 本层 | 125 | 113 | −12 |
| 微码 micro2 | 195 | 162 | −33 |
| 运算 new_alu | 149 | 121 | −28 |
| 地址 addgen | 59 | 57 | −2 |
| 程序计数器 pc | 24 | 24 | 0 |
| CPU 合计 | 552 | 477 | −75（−13.59%） |

CPU 的 ALU 单元保持 47，寄存器保持 117。LUT 与 ALU 相加从 599 降到 524，减少 12.52%。微码本身节省 16.92%，其余 42 LUT 是本次全工程重新映射时的变化，不能将这部分归为手工改写运算电路的收益。CPU 外的 `nes.shared.storage` 仍为 25 LUT、16 ALU、56 FF、1 BSRAM，包含 OAM、混音和指令译码共用逻辑。

| 整机布局布线 | V3.1.31 | V3.1.32 |
|---|---:|---:|
| Logic | 2972 | 2881 |
| LUT | 2788 | 2697 |
| ALU | 184 | 184 |
| FF | 1681 | 1681 |
| 已用 CLS | 2005 | 1971 |
| BSRAM | 9/10 | 9/10 |
| clk_hyperram_user Fmax (MHz) | 81.311 | 91.761 |
| clk_nes_ppu Fmax (MHz) | 10.744 | 11.018 |
| clk_display_pixel Fmax (MHz) | 59.640 | 57.022 |
| setup / hold 违例端点 | 545 / 0 | 538 / 0 |

整机 Logic 减少 91（3.06%）。表中频率来自 Gowin 布线后的同域报告。实际时钟未改，`clk_nes_ppu` 仍为约 5.357 MHz，CPU 通过使能推进。全局时序未签核，仍有 TCK 和跨域时钟关系警告。

## 对照与调试

- 自动生成方案的共享乘积项从 244 降到 207。两次完整构建均得到 477 CPU LUT 和 2881 整机 Logic。位流各 784 行，仅第 19 行生成时间不同。
- 另试过手写的分阶段指令分类。等价测试发现 `$BA`（TSX）及 `$EA`（NOP）在状态 1 被误分类。修正后可达组合全部通过，CPU 占 480 LUT，微码占 164 LUT，整机 Logic 2925。保留资源更少、直接从原表生成的方案。
- 生成时检查每个命中信号及 B 位的真值覆盖。[测试台](../NES/fpganes_4k/tests/microcode_joint_tb.sv) 使用原表的状态控制位检查后继状态是否都在掩码内，覆盖复位入口、全部取指、分支和进位结果。修改 `NextIR`、`NextState` 或微码表时，需要同时核对后继规则和掩码。
- 使用 `--dont-care` 再生成与最终 RTL 逐字节一致，掩码与 V3.1.31 相同。1115 个可达地址逐位比对 38 位，另 933 个地址比较 B 表。CE 保持、复位优先级通过。在工作树内另生成关闭 don’t-care 的对照 RTL，用全 1 掩码比对 2048 个地址全部通过。

## 复现和验证

在 `NES_TangNano4K` 目录下执行以下命令。

```powershell
py -3 tools/generate_microcode_joint_lut.py NES/fpganes/src/MicroCode.v --dont-care --reachable NES/fpganes_4k/tests/microcode_reachable.hex
powershell -NoProfile -ExecutionPolicy Bypass -File NES/fpganes_4k/tests/run_microcode_joint_tb.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File NES/fpganes_4k/tests/run_cpu_regression.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File NES/fpganes_4k/tests/run_cpu_pc_equivalence_tb.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File NES/fpganes_4k/tests/run_nrom_prg_start_tb.ps1 -SharedPPU
powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1
```

四个仿真入口均退出 0，Gowin 综合、布局布线和位流生成完成。本轮只跑与 CPU 相关的回归，未重跑完整 `test.ps1`。

| 仿真 | 结果 |
|---|---|
| 微码 | 可达地址、所有 B 位、后继覆盖、CE 和复位通过 |
| nestest | 5003 条官方指令参考轨迹一致，`$02/$03` 自检均为 0 |
| RAM 与等待 | 写入并校验 2048 字节，插入 189969 个等待周期，单次最大 7 周期 |
| HyperRAM 与 DMA | 64 个字读取，OAM 写入、PPU 读取、CPU 采样各 256 次，复位取消通过 |
| PC | 200000 周期等价对照通过 |
| 共享 PPU 启动 | 延迟参数 30，17 次请求、47 次缓存命中、2 次共享检查 |

## 留存

本记录与 V3.1.32 源码一起提交到本地分支 `exp/nes3132-cpu`。工作树内 `build/base`、`build/onehotfull`、`build/stage`、`build/final` 分别留存基线、首次自动生成、手写对照和最终构建的报告。最终位流为 `build/final/NES4K.fs`，SHA256 为 `7F23A2F6AEE0AEF1146611DBC05E8278094C09916903A54C88A0234A9A9E2165`。尚未上板，后续需验证游戏画面、声音和操作。正式发布目录保持原状。
