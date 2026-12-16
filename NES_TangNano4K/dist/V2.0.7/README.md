# Tang Nano 4K NES V2.0.7 候选构建

V2.0.7 在 V2.0.6 基础上，将 PPU 到本地 CPURAM 写数据输入 DI[*] 的路径设为窄范围 false path，并在 STA 报告中增加全局最差 setup/hold 路径明细。此例外仅按当前接口读写使能互斥假设覆盖该数据输入端；其余时钟域路径仍参与分析。

## 验证

- Gowin EDA V1.9.11.03 Education 完成综合、布局布线、STA 和位流生成。
- 全局摘要：985 setup、19 hold 违例端点。主 setup 剩余项是系统时钟到名称表 RAM 的半周期路径、HyperRAM 用户时钟到 PPU、PPU 到虚拟手柄/CPU 系统寄存器等；hold 剩余项主要为 TCK 状态采样和 HyperRAM 到 PPU PRG 缓存路径。
- TCK 未创建时钟、clk27M 与 clk_nes_ppu 时钟关系无法计算、clk27M_d generic routing 警告仍在，未完成时序签核。
- 未进行实板验证。
- SHA256：$hash

交付工具与用法见 [V2.0.6 README](../V2.0.6/README.md)。
