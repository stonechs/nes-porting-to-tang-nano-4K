# V3.1.5 JTAG CHR 整字访问与地址精简

2026-12-22，基于 V3.1.3，包含工作树中 V3.1.4 的 JTAG 写数据寄存器复用。

## 修改

- JTAG 对 CHR 每次并行读写 32 bit，删除逐字节计数和四次访问状态。
- CHR 仍为 8 KiB。PPU 保持 8 bit 访问，按字节通道写入，下降沿读出后选择对应字节。
- 桥只保存地址位 [16:2]，共 15 位。PRG 地址及写方向直接由已保存的地址和方向生成。
- 更新 CHR BSRAM 实例的半周期时序报告目标。

## 仿真

完整 test.ps1 通过。最终 RTL 的 CHR 四通道、PPU 字节读写、PRG、元数据及 Mario JTAG 到 HyperRAM 端到端仿真通过。

## 构建结果

Gowin V1.9.11.03 Education 综合、布线和位流生成通过。

| 指标 | V3.1.4 方案 | 本次 |
|---|---:|---:|
| Logic | 4246/4608 | 4265/4608 |
| 寄存器 | 2704 | 2655 |
| BSRAM | 10/10 | 10/10 |
| PHY Fmax | 79.994 MHz | 75.017 MHz |
| system Fmax | 50.680 MHz | 50.005 MHz |
| PPU Fmax | 6.947 MHz | 6.928 MHz |
| 全局 setup / hold 违例 | 711 / 1 | 667 / 0 |

寄存器减少 49 个，Logic 增加 19。PHY 同域余量很小，全局时序未签核。尚未上板。

位流位于 `build/chr_word_20261222_120940/NES_TangNano4K/NES/fpganes_4k/impl/pnr/fpganes_4k.fs`，SHA256 为 `FFEBCE758C1ECB9743F0B40300A25EF2EDB9745BC9CDD18FB0F2D10EA58C96E8`。
