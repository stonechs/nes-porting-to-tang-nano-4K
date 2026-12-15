# V2 合入后验证

2026-12-14 在 `D:\2026work\hi631nes` 下对独立的 `NES_TangNano4K` 工程执行构建和专项回归。

## 构建

- Gowin EDA V1.9.11.03 Education 完成综合、布局布线、静态时序分析和位流生成。
- 逻辑资源 4401 / 4608，BSRAM 9 / 10。
- `clk_system` 仍有 3 个 setup 违例端点，TNS 为 -2.533 ns。报告仍包含 TCK 未约束和时钟关系警告。
- 本次生成的 `NES/fpganes_4k/impl/pnr/NES4K.fs` SHA256 为 `798B395C749458B70D6AAA1C7E6591F05E89AEBDE463DDC6D8F62E827BC2AA7E`。
- 原发布位流 `dist/V2/NES4K_V2.fs` SHA256 为 `37C2DDCBF3CF96E492800F263C1886F43A8F96FB1FEF03C38939943DF20804FC`。重新构建的位流与原发布位流字节不同，尚未对新位流进行实板验证。

## 仿真

`test.ps1` 退出码为 0。名称表测试覆盖 2048 次写入，PPUDATA 测试覆盖 14 个启动偏移，CHR/JTAG 写入窗口测试及 HyperRAM CPU burst、本地 CHR/VRAM 测试均通过。

本次未写入 FPGA。原 V2 发布位流的实板验证记录见 `dist/V2/RELEASE.md`。
