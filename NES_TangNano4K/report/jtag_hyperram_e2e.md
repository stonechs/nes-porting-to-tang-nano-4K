# USER1 到 HyperRAM 联合仿真

2026-12-21，基于 acpu 工作树的 JTAG PRG 32 bit 试验版本。

## 方法

使用 `balloon.NES`，检查 iNES 文件头并读取 PRG 起始 32 字节。模拟 USER1 的 TCK、TDI、Capture/Shift、Update 信号，经过实际 USER1 加载器、PRG 桥、LiteX 适配层和生成的 HyperRAM IP。数字器件模型按 HyperBus CA 的 16 bit 字地址存储 DQ 字节，模拟固定延迟和 RWDS 写掩码。PHY 为 75 MHz，系统为 37.5 MHz，PPU 为 5.357143 MHz。

测试同时检查 Wishbone 回读及模拟 TDO 的 32 bit 数据，并记录请求、IP 锁存、CA、DQ 和 ACK。模型依据 [Infineon HyperRAM 手册表 3](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0642-s27ks0642-3.0-v-1.8-v-64-mb-8-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=11) 解码地址。

## 结果

| 标称 TCK | PRG 写入 | PRG 回读 | 结果 |
| --- | --- | --- | --- |
| 1 MHz | 8 个 32 bit 字 | 8 个字 | 全部匹配 |
| 100 kHz | 8 个 32 bit 字 | 8 个字 | 全部匹配 |

两档均记录 16 笔 PRG 请求、32 个物理模型写入字节、0 个回读不匹配。首字为 `0x008D00A9`。每笔写请求到适配层 ACK 约 533.4 ns，模型在 ACK 后约 147.7～174.3 ns 收到首字节，约 227.7～254.3 ns 收到末字节。读 ACK 约 880～906.7 ns。以上为仿真时间。

## 复现

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\NES\fpganes_4k\tests\run_jtag_hyperram_e2e_tb.ps1 -TckKhz 1000
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\NES\fpganes_4k\tests\run_jtag_hyperram_e2e_tb.ps1 -TckKhz 100
```

默认使用 `NES_TangNano4K/roms/balloon.NES`，可通过 `-Rom` 指定无 trainer 的 iNES 文件。日志可重定向保存。

## 边界

仿真使用理想数字器件和模拟 JTAG 信号，未模拟 GW_JTAG 硬核、板级延迟、信号完整性及器件温度/刷新时序。写 ACK 早于模型收到 DQ，仿真中的后续读写间隔足以完成写入。实板 Balloon PRG 回读仍失败，原因尚未确定。
