# Experiment record: nes329-area

## Goal
通过时分复用和共用片内 RAM，将整机 PNR Logic 降低至少 10%，保留当前游戏与音视频功能。

## Baseline
- Repository: D:\2026work\hi631nes
- Base ref: V3.1.28
- Base commit: 2eb96340ac5829b70540a5da0f699ec0dff5a897
- Experiment mode (detached / long-lived branch): Branch
- Started (local time): 2026-12-24 10:31:29 -05:00

## Changes
四通道 APU 共享，CPU 指令表和音频表使用次级 OAM 的空闲空间。简化加减器、HyperRAM 启动和片选、USER1 地址和音频分频。见[完整实验记录](NES_TangNano4K/docs/area_v3.1.29.md)。

## Build and test
`powershell -NoProfile -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1` 两次通过。专项测试的命令、证据和候选 A 至 J 记录见链接。没有进行板测。

## Measurements
| PNR | V3.1.28 | V3.1.29 |
|---|---:|---:|
| Logic | 3142 | 2803 |
| FF | 1573 | 1672 |
| CLS | 1979 | 1960 |
| BSRAM | 10 | 10 |

## Conclusion
Logic 降低 10.79%，混音增加固定延迟，仍需验证实板与全局时序。

## Archive
本地分支 `exp/nes329-area`，结果保存在 `build/final` 和 `build/regression`。上一轮记录可从 `V3.1.28:EXPERIMENT.md` 取得。
