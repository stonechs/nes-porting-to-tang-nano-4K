# V3.1.2 候选修复记录

2026-12-22，基于 V3.1.1（6083083）和审查提交 027adda。尚未发布位流。

## 本次修复

- SDC 将 PPU 生成时钟边沿从 `{15 29 43}` 调整为 `{13 27 41}`。两个分频器同沿释放复位时，PPU 首次上升沿为 PHY 第 7 个上升沿，距 system 首沿 80 ns。Gowin 报告确认 PPU 上升沿为 80 ns。实际 PLL 锁定和复位释放的相位仍需板级核对。
- PPU 帧重锚同时清除精灵溢出标志。
- 将 Mapper 的 CHR 写许可接到 NES 对外的写使能。名称表写入和加载器写入继续有效。
- 新增帧重锚溢出和 CHR 写权限回归，加入 test.ps1。

## 验证

基于干净提交导出的源码覆盖本次改动，使用原提交的引脚约束运行 Gowin V1.9.11.03 Education 综合、布局布线、STA 和位流生成。结果位于 `build/sdc_fix_v312/source/NES_TangNano4K/NES/fpganes_4k/impl/pnr/`。

| 指标 | V3.1.1 | 本次构建 |
|---|---:|---:|
| 全局 setup 违例端点 | 819 | 681 |
| 全局 hold 违例端点 | 3 | 2 |
| PHY Fmax | 75.668 MHz | 86.212 MHz |
| system Fmax | 54.227 MHz | 55.229 MHz |
| PPU Fmax | 6.155 MHz | 5.937 MHz |

RTL 和约束同时变化，端点数量变化不能全部归因于 SDC。最差 system 到 PPU 表项仍有 −37.211 ns，涉及 HyperRAM 返回数据到 CHR 写端。读写互斥与返回数据采样需进一步验证。PHY 到 system 同步首级仍有 −0.029 ns hold。TCK 和显示跨域警告仍存在。时序未签核，未进行实板验证。

原有 CPU 本地 RAM、PPUDATA、Sprite 0、APU 定时器专项回归通过。定向探针确认帧重锚清除 overflow，CHR-ROM 保持原值、CHR-RAM 可写。

## 遗留

- 按要求保留 HyperRAM 读取延迟。ACK 与数据同拍返回的跨域风险仍待处理。
- Simple2x 行重复和末行缺失涉及生产与显示行速率差，仍需设计并验证缓冲所有权和帧调度。
- APU 同拍 IRQ 读取、长度重装与递减竞争、帧计数写入边界需对照硬件行为进一步验证。尚未修改 APU。
- PPU 渲染期 OAM 与调色板写入、JTAG HOLD 与未完成事务的边界仍需验证。
- 保留 V3.1.1 发布件。候选位流位于上述构建目录，尚未发布。
