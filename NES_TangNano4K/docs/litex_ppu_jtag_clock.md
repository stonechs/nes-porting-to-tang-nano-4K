
# USER1 与 CHR 使用 PPU 时钟

2026-12-21，LiteX 实验分支，PHY 75 MHz、系统 37.5 MHz、PPU 5.357143 MHz。

- USER1 同步采样、命令处理、Wishbone ROM Bridge、配置寄存器和虚拟手柄串行端口均使用 PPU 时钟。硬件 TAP 仍由外部 TCK 驱动，USER2 保留原实现。
- CHR BSRAM 在 PPU 下降沿读写，取代系统时钟延迟写入。加载器在 PPU 上升沿输出地址及数据，下降沿写入。
- PPU 分频在 ROM 加载期间持续运行。独立复位同步器在时钟恢复后保持 USER1 和 ROM Bridge 复位两个 PPU 边沿。
- HyperRAM 和 CPU 本地 RAM 保持系统时钟。PRG 请求与应答继续使用握手机制。
- 删除原 CHR 三周期例外，保留 PPU 上升至下降沿的时序检查。

## 验证

USER1 1 MHz 外部 TCK 数字联合仿真验证配置、CHR 写入与回读、PRG 握手、ROM 有效标记、PPU CHR 读写及手柄位序。仿真直接驱动 GW_JTAG 输出信号，未验证物理 TDO 或板级 TCK 极限。

Gowin V1.9.11.03 Education 在独立输出目录完成综合、布局布线和 STA。PHY Fmax 73.402 MHz，目标 75 MHz；系统 Fmax 33.628 MHz，目标 37.5 MHz；PPU Fmax 7.401 MHz，目标 5.357 MHz。全局 170 个 setup、1 个 hold 违例端点，仍有 TCK 与时钟关系警告。

CHR 写入路径最差 setup slack +25.776 ns，JTAG 配置至 CHR DI 为 +48.984 ns。逻辑 3578/4608，寄存器 2253，BSRAM 9/10。

报告位于 NES/fpganes_4k/impl/timing_ppu_jtag_final_20261221_021221/NES/fpganes_4k/impl/pnr/。位流未上板，时序尚未签核。

## 2026-12-21 · CPU 工作 RAM 与实体按键改用 PPU 时钟

CPU 2 KiB 工作 RAM 改为 PPU 下降沿读写，CPU 在第 2 相位使用数据。实体按键双级同步、事件锁存及长按计时改为 PPU 上升沿。10 ms 计数改为 53,571 个 PPU 周期。移除原 PPU 到 CPU RAM DI 的例外，增加下降沿时序检查。

重新布线结果为 PHY Fmax 78.198 MHz，系统 54.224 MHz，PPU 8.038 MHz。CPU RAM 上升至下降沿最差 setup slack +33.167 ns，下降沿至 PPU 上升沿 +57.182 ns。全局仍有 466 个 setup、0 个 hold 违例，主要关注系统到 PPU 跨域路径。时钟关系和 TCK 警告仍需处理。

报告位于 NES/fpganes_4k/impl/timing_ppu_cpuram_buttons_20261221_022842/NES/fpganes_4k/impl/pnr/。尚未上板。

完整 test.ps1 回归通过，新增 6502 程序验证工作 RAM 写入、读取及镜像，实体按键短按、长按与事件清除测试通过。系统同域达标，跨域时序尚未签核。
