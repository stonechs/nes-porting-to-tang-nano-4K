# V3.1.26 · 精灵与显示资源优化

2026-12-24 01:47:21 −05:00，从 `D:/2026work/hi631nes` 的 V3.1.25（`c0f0a4c75af1f84e095f30e82bcbf5cc4234061c`）建立 `D:/2026work/experiments/nes326-area`，本地分支 `exp/nes326-area`。本轮检查 PRG、DMA 和 HDMI 中重复保存的状态，并比较精灵计数器编码的收益。保留 PRG 缓存，选用 E，布线 Logic 3980 → 3860，FF 2297 → 2259，空闲 CLS 110 → 127。各候选的报告、位流和输入快照保存在工作树 `build/A` 至 `build/E`，复建和专项仿真分别见 `build/final`、`build/regression`。全局 STA 未签核。2026-12-24，`ce41dd7` 的 E 复建位流通过易失 SRAM 校验，Pig 全量回读一致，CPU 暂停已解除，画面、声音和输入待确认。见[设计、复现命令和测试范围](NES_TangNano4K/docs/sprite_video_v3.1.26.md)。可用 `git log -1 --format=%H -- NES_TangNano4K/docs/sprite_video_v3.1.26.md` 查询归档提交。

# V3.1.25 · 主 OAM 与调色板共享 BSRAM

2026-12-24 01:21:08 −05:00，仓库 `D:/2026work/hi631nes`，基于实板确认后的 V3.1.24 `1a9f0acd6817ef9c1de103ea8591d38fa681e34b`，在独立工作树 `D:/2026work/experiments/nes325-area` 创建 `exp/nes325-area`。利用 $2004、$2007 互斥写和每像素两个读时隙，验证能否消除调色板寄存器及读选择器。选用 C，布线 Logic 4130 → 3980，FF 2448 → 2297，空闲 CLS 50 → 110，BSRAM 10/10。全局时序未签核。2026-12-24，`3a3656f` 的 C 复建位流通过 SRAM 校验和 Pig 全量回读，CPU 暂停已解除。用户随后确认 Pig 显示正常，声音尚未确认。工作树 `build/A` 至 `build/D` 和 `build/final` 保留本地报告、候选位流和输入快照。详见[复现命令、测量和验证记录](NES_TangNano4K/docs/ppu_palette_v3.1.25.md)。归档提交可用 `git log -1 --format=%H -- NES_TangNano4K/docs/ppu_palette_v3.1.25.md` 查询。

# V3.1.24 · 二级 OAM 与 TND 混音共享 BSRAM

2026-12-24 00:53:34 −05:00，从主线 `83ecbb32805581d88ffd19925b3b3021f3f06109` 在 `D:/2026work/experiments/nes324-area` 建立 `exp/nes324-area`。验证二级 OAM 的空余空间能否存放四通道混音表，并保持原有取数时刻。选用 E，4211 → 4130 Logic，空闲 CLS 38 → 50，BSRAM 仍为 10/10。保留本机 `build/` 下的日志、候选和位流。详见[方案、测试和时序对照](NES_TangNano4K/docs/oam_tnd_v3.1.24.md)。归档提交可通过 `git log -1 --format=%H -- NES_TangNano4K/docs/oam_tnd_v3.1.24.md` 查询。2026-12-24，提交 `123728d` 的 E 版通过实板 SRAM 校验和 Pig 全量回读，用户随后确认实板工作正常，未独立采集画面与音频。

# V3.1.23 · PPU 二级 OAM 存储优化

2026-12-23 23:49:02 −05:00，仓库 D:/2026work/hi631nes，从 V3.1.22 的 `dc7e5b7d7404c16eced8e4702ff820381e55a4c4` 新建分支 `exp/nes323-ppu-area`，工作树 D:/2026work/experiments/nes323-ppu-area。将四通道混音表改为逻辑实现，尝试把释放的单块 BSRAM 分配给 32 字节精灵临时表，评估整机资源与时序。

详见[方案、命令、测量与验证范围](NES_TangNano4K/docs/ppu_oam_area_v3.1.23.md)。候选、报告和位流保存在工作树的 `build/`。归档提交可用 `git log -1 --format=%H -- NES_TangNano4K/docs/ppu_oam_area_v3.1.23.md` 查询。

# 双 Pulse 扫频复用 · V3.1.22

2026-12-23 21:02:09 −05:00，从 `6a5b8cc0be3a464b844d1eaeb2d39858a62b91be` 新建分支 `exp/nes322-pulse`，工作树为 `D:/2026work/experiments/nes322-pulse`。比较移位器和算术单元在空闲拍及半周期复用的收益。采用 R，整机 4306 → 4281 Logic，空闲 CLS 30 → 31。各方案和最终复建结果保留在本工作树 `build/`。见[复现命令、方案取舍和验证边界](NES_TangNano4K/docs/pulse_sweep_v3.1.22.md)。归档提交可用 `git log -1 --format=%H -- NES_TangNano4K/docs/pulse_sweep_v3.1.22.md` 查询。

# APU 面积优化实验 · nes320-apu-area

- 2026-12-23 20:22:56 −05:00 从第二轮 HDMI 的 `722e1be308f222449e5663781ab0692bb18514eb` 开始。仓库为 `D:\2026work\hi631nes`，独立工作树为 `D:\2026work\experiments\nes320-apu-area`，分支为 `exp/nes320-apu-area`。
- 目标是在四路输出和控制时序逐拍一致的前提下降低整机 Logic 和 CLS。对比混音表映射、帧序列和噪声定时器编码、长度计数器编码。
- [设计、调试、命令及测量结果](NES_TangNano4K/docs/apu_area_v3.1.20.md)。各组输出保留在本工作树 `build/`，归档提交用 `git log -1 --format=%H -- NES_TangNano4K/NES/fpganes/src/apu.v` 查询。未合入主线或推送。

# HDMI 面积优化实验 · nes320-hdmi-area

## 第二轮 · 2026-12-23

- 实验仓库为 `D:\2026work\hi631nes`，本轮工作树为 `D:\2026work\experiments\nes320-hdmi-area2`，本地分支为 `exp/nes320-hdmi-area2`。
- 起点为 `exp/nes320-hdmi-area` 的 `0183c92e1a75598ebfc2f28a7b9a7b9beebf1338`，开始时间为 19:39:52 −05:00。目标是在保持逐拍编码和封包内容的前提下减少整机面积。
- 设计、对照组合、复现命令、调试记录、报告位置和位流校验值见 [HDMI 第二轮优化记录](NES_TangNano4K/docs/hdmi_area_round2_v3.1.20.md)。实验输出保留在本工作树的 `build/`，用 `git log -1 --format=%H -- EXPERIMENT.md` 查询归档提交。
- 选用 FHJK。整机综合 HDMI 从 454 降至 407 LUT，布线 Logic 从 4367 降至 4318，CLS 从 2279 增至 2284。双配置逐拍对照、默认 HDMI、Simple2x、帧重对齐和整机构建通过。全局 973 个 setup 违例端点，0 个 hold，未上板。未合入主线或推送。

## 第一轮目标与基线

验证音频缓冲复用、BCH 顺序移出和 TMDS 算术简化能够节省多少整机资源，并保持基线的三路输出码字。

- 仓库为 `D:\2026work\hi631nes`，基线为 V3.1.20，`3fb858c9e5c446d28f76a8e390682313b8816513`。
- 2026-12-23 19:00:59 −05:00 开始，在独立工作树 `D:\2026work\experiments\nes320-hdmi-area` 使用本地分支 `exp/nes320-hdmi-area`。

## 决策与验证

保留四个样本位置加首样本暂存、BCH 校验顺序移出、完整音频包有效位常量化。原有 TMDS 编码器保持不变。设计推导、七组独立综合数据、复现命令和调试结果见 [HDMI 设计与调试记录](NES_TangNano4K/docs/hdmi_area_v3.1.20.md)。

| 方法 | 基线 | 优化 |
|---|---:|---:|
| 整机综合 sample_tx LUT / FF | 587 / 351 | 454 / 300 |
| 整机布线 Logic / CLS | 4497 / 2297 | 4367 / 2279 |
| 像素域 Fmax | 41.183 MHz | 51.262 MHz |
| 全局 setup / hold 违例端点 | 967 / 0 | 967 / 0 |

Verilator 逐拍比对通过，优化位流已通过 SRAM 校验和三轮 PRG 到 CHR 实板测试。用户确认 Pig 运行正常。全局时序仍未签核。保留 `build/hdmi/` 下的输入快照、报告和候选位流，仅存本机。无主线合入、远端推送或发布操作。

## 归档

优化代码和仿真回归见 `cb9617f`，板测记录随后补充。用 `git log -1 --format=%H -- EXPERIMENT.md` 查询本记录的提交号。后续应先检查实验记录中未采用的方案及复测条件，再开始新一轮优化。
