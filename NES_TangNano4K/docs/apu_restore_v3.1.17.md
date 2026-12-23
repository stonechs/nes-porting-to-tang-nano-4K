# V3.1.17 恢复 APU

- 恢复两路 Pulse、Triangle 和 Noise。DMC 继续裁剪，保留 HDMI-a、Gowin HyperRAM 和原 Mapper 通路。
- 4K 顶层将 PRG/CHR 容量标志限制在 USER1 加载器支持的 NROM 范围。初次恢复构建有 18 个 LUT 无法放置，约束后布线成功。
- 2026-12-23 使用 Gowin V1.9.11.03 Education 完成综合、布局布线和位流生成。Logic 4592/4608，FF 2780，BSRAM 10/10。资源余量很小。
- STA 报告 1069 个 setup、0 个 hold 违例端点，尚未时序签核。各时钟报告 Fmax：HyperRAM 用户域 75.336 MHz，NES PPU 域 6.480 MHz，显示像素域 45.143 MHz。
- 全量 `test.ps1` 及 PRG 缓存、JTAG PRG 字访问、OAM DMA 专项仿真通过。
- 位流写入易失 SRAM 并校验成功，Balloon ROM 18434 个字回读匹配。画面与声音仍需现场确认。Flash 未写入。
- 位流 SHA256 `944266484A016D168BF157F6657E31BF9315AB28399FCF13C02A5F916A0EAEE7`。交付件见 [V3.1.17](../dist/V3.1.17/README.md)。
