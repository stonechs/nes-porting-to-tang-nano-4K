# V3.1.8 正式版本

2026-12-22。正式版本包含 V3.1.6 的 CPU PC 加法器共享和 V3.1.7 的 JTAG ROM 透传。此次版本升级仅更新版本标识及说明，RTL 与 V3.1.7 一致。

- JTAG 的 PRG、CHR、META 共用上游稳定总线，移除桥内 48 位锁存。
- USER1 忙碌时保护在途扫描数据。
- Gowin 整机 Logic 4236/4608，寄存器 2607，BSRAM 10/10。HyperRAM 参考时钟 Fmax 76.032 MHz，余量较小。
- 最终 RTL 的 21 个 RTL 回归脚本及 Python 测试通过，PC、JTAG 透传和忙碌保护专项通过。Gowin 综合、布线及位流生成完成。尚未上板，跨时钟警告仍需关注。

详细对照见 [CPU 优化](cpu_pc_area_v3.1.6.md) 和 [JTAG 透传](jtag_rom_passthrough_v3.1.7.md)。本次未发布新的位流包。
