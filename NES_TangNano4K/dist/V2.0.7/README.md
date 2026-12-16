# Tang Nano 4K NES V2.0.7 候选构建

V2.0.7 在 V2.0.6 基础上，将 PPU 到本地 CPURAM 写数据输入 DI[*] 的路径设为窄范围 false path，并在 STA 报告中增加全局最差 setup/hold 路径明细。此例外仅按当前接口读写使能互斥假设覆盖该数据输入端；其余时钟域路径仍参与分析。

## 交付文件

- `NES4K_V2.0.7.fs`：Tang Nano 4K / GW1NSR-4C 位流。
- `NES4K_V2.0.7_bundle.zip`：位流、USER1 ROM 加载脚本、键盘虚拟手柄及 D2XX/JTAG 依赖模块。
- ROM 文件不包含在交付包中。加载脚本需要按本工程 USER1 布局准备的 `.bin` 载荷，不能直接加载标准 `.NES` 文件。

先在 Gowin Programmer 中执行 **SRAM Program and Verify**（operation index 4）。再通过 USER1 加载 ROM；运行 `virtual_controller.py` 可打开键盘手柄窗口。Flash 操作不会用于此流程。

## 验证

- Gowin EDA V1.9.11.03 Education 完成综合、布局布线、STA 和位流生成。
- 全局摘要：985 setup、19 hold 违例端点。主 setup 剩余项是系统时钟到名称表 RAM 的半周期路径、HyperRAM 用户时钟到 PPU、PPU 到虚拟手柄/CPU 系统寄存器等；hold 剩余项主要为 TCK 状态采样和 HyperRAM 到 PPU PRG 缓存路径。
- TCK 未创建时钟、clk27M 与 clk_nes_ppu 时钟关系无法计算、clk27M_d generic routing 警告仍在，未完成时序签核。
- 2026-12-16：Tang Nano 4K / GW1NSR-4C SRAM Program and Verify 通过，User Code `0x0000FAE7`；Mario USER1 载荷 18,434 个字全量回读通过。Flash 未写入。最后几列画面效果待用户确认。
- 位流 SHA256：`2686F27E71F81B97FBD79EC1CD44E023D2503970879323C7F71AEB5A9B6C3F9D`
