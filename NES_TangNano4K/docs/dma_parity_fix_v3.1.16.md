# V3.1.16 OAM DMA 黑屏诊断

APU 关闭分支遗漏了 odd_or_even 驱动。该信号原由 APU 的 InternalClock 输出，DmaController 用它在 CPU 奇偶周期启动和推进 OAM DMA。缺失时 DMA 可停在启动等待，CPU 停在写 $4014 后的 $C099，PPUMASK 保持 $00。

关闭 APU 时新增独立的一位寄存器，在每次 apu_ce 翻转，复位为 0。APU 启用时仍使用原输出。

实板临时探针采到修复前 PPUCTRL=$90、PPUMASK=$00，多个扫描线的 PC 均为 $C099。修复后探针采到 PPUMASK=$1E、渲染使能为 3，PC 在多个地址运行。探针额外取消了 USER1 读操作对 load_ready 的影响，以减少读回干扰。正式位流已恢复下载。

APU 关闭 DMA 专项仿真、Gowin 构建、SRAM 校验及 Balloon 全量回读通过。显示器画面待确认。此问题可解释 APU 关闭版本的黑屏，启用 APU 的早期黑屏原因仍需独立验证。
