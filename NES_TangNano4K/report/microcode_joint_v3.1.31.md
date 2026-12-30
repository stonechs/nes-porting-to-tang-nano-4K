# V3.1.31 CPU 微码联合 LUT

基于 V3.1.30，将微码 L、A 和 B 译码联合映射到 LUT。生成器使用 --dont-care，按复位后保守可达状态对 L+A 做不关心优化，B 对全部操作码保持精确。保留微码时钟使能和复位行为。

## 资源

相同 Gowin 布线配置下，V3.1.30 → V3.1.31：

| 指标 | V3.1.30 | V3.1.31 |
| --- | ---: | ---: |
| Logic | 2813 | 2972 |
| LUT | 2629 | 2788 |
| ALU | 184 | 184 |
| FF | 1663 | 1681 |
| BSRAM | 10 | 9 |
| clk_hyperram_user Fmax (MHz) | 85.308 | 81.311 |

释放一块 BSRAM，增加 159 Logic。无 DC 方案比 DC 方案多 76 Logic。修改 CPU 的 NextIR、NextState 或 StateCtrl 时须重新生成并检查可达状态。

## 验证

- 正式工作树完整 test.ps1 重跑通过，独立 CPU regression 通过。首次全量回归遇到 Windows PATH 运行库冲突，已通过测试进程隔离修复。

- 联合微码专项覆盖 1115 个可达组合、全部 B 输出、复位与使能；CPU nestest 5003 条、压力及 HyperRAM OAM DMA 回归通过。
- 2026-12-24，GW1NSR-4C 易失 SRAM 编程校验通过。验证位流 SHA256 为 A4F284E061A231E4418BA9DFE0880CE9FF0BB3F2001AB9F03E63AA8A2283E2F1。
- Mario 18434 个字全量回读一致，采集约 8 秒画面并观察到场景变化。音频、手柄和长期稳定性尚未单独验证。
- 正式主线工作树重新执行 build.ps1，综合、布局布线和位流生成成功。重建位流 SHA256 为 7421FAA155DCF388247DC77A89F78D97FFAF5FC2D08737AF5BC30C8A2D900230；与上板位流逐行比较仅第 19 行生成时间不同。全局时序未签核，仍有 TCK 未创建及跨时钟关系警告。
