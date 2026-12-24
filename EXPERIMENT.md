# V3.1.27 精灵图案传送实验

## 目标与基线

复用绘制移位器，减少八个精灵槽的并行数据选择逻辑。以整机布线后的 Logic、FF 和空闲 CLS 决定取舍，保留原时钟、游戏硬件接口和显示功能。

- 仓库 `D:\2026work\hi631nes`，基线 `V3.1.26`（`6757153306ac1ffc6bcfedcce08bc2102902ae9b`）。
- 长期分支 `exp/nes327-area`，独立工作树 `D:\2026work\experiments\nes327-area`，开始于 2026-12-24 02:29:26 -05:00。
- A 分别传两平面。B 另将 X 改为串行。C 合并两平面的移位使能。最终采用 A，给槽首参数明确标注位宽并简化相同的使能条件。

## 测量与复现

| 项目 | 基线 | 最终 A |
|---|---:|---:|
| 布线 Logic | 3860 | 3789 |
| FF | 2259 | 2259 |
| 空闲 CLS | 127 | 142 |
| SpriteSet 综合 LUT | 292 | 232 |
| HyperRAM 用户域 Fmax MHz | 88.952 | 77.083 |

详细结果、测试命令、限制和位流哈希见[设计与验证记录](NES_TangNano4K/docs/sprite_shift_v3.1.27.md)。保留工作树 `build/A`、`build/B`、`build/C`、`build/final`、`build/regression-final` 及 `build/negative_control`，不加入发布目录。源码与测试归档在本分支。未上板，复建位流等待实板验收。
