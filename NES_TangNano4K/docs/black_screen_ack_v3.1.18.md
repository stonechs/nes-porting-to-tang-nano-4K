# V3.1.18 黑屏排查

2026-12-23。V3.1.17 恢复 APU 后现场报告黑屏。临时 DVI 诊断位流保留 APU 运算，通过 USER1 采样发现 CPU 未写 PPUCTRL/PPUMASK；不同布线下复位向量总线采样出现差异。一次采样读到 $FFFC/$FFFD 为 E7/E7，Balloon 预期 00/C0。另一诊断布线中 $FFFC 的总线和 HyperRAM 数据均为 00。诊断位流改变了布局及 HDMI 输出，证据尚不足以确认唯一根因。

V3.1.18 将 Gowin HyperRAM 适配层的外部 ACK 延后一个 75 MHz 用户时钟周期。读数据在内部 ACK 产生时写入 rword，外部 ACK 在下一拍发布。写 ACK 同样延后一拍。该调整为数据到 NES 的路径增加稳定时间。

Gowin V1.9.11.03 Education 完成布局布线和位流生成。STA 仍有 1035 个 setup、0 个 hold 违例端点，未签核。HyperRAM 用户域报告 Fmax 75.072 MHz。全量 test.ps1 及 Gowin word、PRG cache、JTAG PRG word、HyperRAM DMA 专项仿真均通过。Gowin word 增加了 ACK 晚于数据一拍的断言。

SRAM 写入校验及 Balloon 18434 个 32 位字回读通过，加载耗时 6.140 秒。画面和声音待现场确认。Flash 未写入。位流 SHA256 `4E86B83FF13EF3147CF7C81C82DA2AA77C2191D9F3A2F6799A90FCF2654D8C5D`。
