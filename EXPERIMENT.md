# Experiment record: V3.1.30 L+A+B 联合 LUT

## Goal
- Hypothesis: 展开微码 L 到 A 的译码，联合优化 B 的操作码译码，用 LUT 替代一块微码 BSRAM。
- Configuration: 开启 --dont-care。

## Baseline
- Repository: D:\2026work\hi631nes
- Base ref: e6818ec
- Base commit: e6818ec955cca4a83539adaeb081db1aa2afd2ea
- Started: 2026-12-24

## Changes
- 将 L[{IR,State}] 与 A[L[4:0]] 预组合为展开控制字，B[IR] 加入同一次多输出乘积项覆盖。保留时钟使能与复位语义。
- 脚本 generate_microcode_joint_lut.py 支持 --dont-care。状态图从复位 (IR=0, State=0) 出发，允许任意新操作码、进位、跨页及分支结果。共 1115 个可达组合，933 个组合对 L+A 为不关心。B 对所有操作码保持精确。
- 多输出覆盖生成 244 个共享乘积项。实际映射由 Gowin 综合决定。
- 状态图依赖 cpu.v 的 NextIR、NextState 和 StateCtrl。修改这些逻辑后必须重新核验。

## Build and test
- Gowin EDA V1.9.11.03 Education：在 NES_TangNano4K 下运行 gw_sh.exe NES/fpganes_4k/run_all.tcl。
- 运行 NES/fpganes_4k/tests/run_microcode_joint_tb.ps1，检查复位、CE、所有可达项和全部 B 输出。
- 启用 DC 的版本另运行 run_cpu_regression.ps1。nestest 5003 条、CPU stress、HyperRAM OAM DMA 和复位重启通过。
- 关闭 DC 的版本逐项检查全部 2048 组合。
- 日志位于 NES_TangNano4K/NES/fpganes_4k/impl/sim/experiment_logs。

## Measurements

| 指标 | V3.1.30 | 本次 | 方法 |
| --- | ---: | ---: | --- |
| Logic | 2813 | 2972 | PNR NES4K.rpt.txt |
| LUT | 2629 | 2788 | PNR |
| ALU | 184 | 184 | PNR |
| Register | 1663 | 1681 | PNR |
| BSRAM | 10 | 9 | PNR |
| clk_hyperram_user Fmax MHz | 85.308 | 81.311 | 布线时钟摘要 |

## Conclusion
- LUT 实现释放 1 块 BSRAM，增加逻辑资源。DC 版本比无 DC 版本少 76 Logic。
- 已完成以下 SRAM 和 Mario 画面验证，尚未完成全时钟域时序签核。Gowin 报告仍有 TCK 未创建及跨时钟关系警告。
- 实验不合并、不推送。需要 BSRAM 时可考虑此实现。

## Archive
- 保留实验源、生成器及测试。提交号见 Git 日志。
## Board validation 2026-12-24
- GW1NSR-4C，Gowin USB Cable FT2CH，通道 0。SRAM Program and Verify 成功，未写 Flash。
- 位流：NES_TangNano4K/NES/fpganes_4k/impl/pnr/NES4K.fs。SHA256 A4F284E061A231E4418BA9DFE0880CE9FF0BB3F2001AB9F03E63AA8A2283E2F1。
- 用 V3.1.28 USER1 加载脚本加载现有 mario.NES。HOLD 0x10、WRITE 0x30、READBACK 0x10、RESUME 0x00，18434 words 全量回读一致，耗时 4.522 秒。
- USB3 Video Camera 采集约 8 秒、452 帧。检查第 15、120 帧和末帧，可见 Mario 1-1 场景变化。截图和加载日志位于 impl/sim/experiment_logs。
- 未验证音频、手柄输入及长时间稳定性。
