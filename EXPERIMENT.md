# Experiment record: nes328-area

## Goal
保持当前 NES 功能，布线后的 Logic 从 3789 降低至少 10%，即至多 3410。验证按 NROM 请求宽度精简 HyperRAM 接口的效果。

## Baseline
- Repository: D:\2026work\hi631nes
- Base ref: exp/nes327-area, V3.1.27
- Base commit: 5f14ebfadb319d0565d01be75484653fd3bacd74
- Experiment mode: Branch, exp/nes328-area
- Started (local time): 2026-12-24 08:25:10 -05:00
- 初始工作树仅有实验工具更新的 EXPERIMENT.md。主线已有改动未动。

## Changes
在独立工作树中将默认控制器改为固定 32 位访问的 x8 HyperRAM PHY，保留原厂编译选项。增加引脚和加载桥至 CPU/DMA 集成测试，版本 V3.1.28。

## Build and test
| Type | Exact command | Result |
|---|---|---|
| Build | `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1` | C 和复建的配置位相同 |
| Test | `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\NES\fpganes_4k\tests\run_compact_hyperram_tb.ps1` | 两项通过 |
| Regression | [21 组脚本与参数](NES_TangNano4K/docs/compact_hyperram_v3.1.28.md) | 21/21 通过 |

## Measurements
| Metric | Baseline | Experiment | Method |
|---|---:|---:|---|
| Logic | 3789 | 3142 | PNR |
| FF | 2259 | 1573 | PNR |
| CLS | 2162 | 1979 | PNR |
| BSRAM | 10 | 10 | PNR |
| User Fmax (MHz) | 77.083 | 91.222 | STA |

## Conclusion
Logic 减少 17.08%。全局 STA 尚未签核。2026-12-24 已通过 SRAM 校验、两轮 64 KiB 互补图案及 Pig 载荷全量回读。尚待确认持续执行、画面、声音及采样裕量。

## Archive
- Commit: 本记录所在的 V3.1.28 实验提交。
- Branch or tag: exp/nes328-area
- Kept outputs: 本地 build/A、build/B、build/C、build/final、build/regression，未修改正式 dist。
