# V3.1.3 UART 裁剪

2026-12-22，基于 V3.1.2（29a92e5），当前 acpu 工作树。

## 修改

- NES 核心增加 ENABLE_UART 参数，默认启用，保留 9K 工程行为。
- 4K 顶层禁用 UART 收发和 $4020–$402F 译码，移除 UART 顶层端口、引脚约束和 Gowin 工程中的串口源文件引用。
- JTAG USER1 ROM 加载、虚拟手柄和 HDMI 音频保持原有连接。

## 验证

- 独立源码副本中完整 test.ps1 回归通过。原工作树首次运行因旧仿真目录残留 C++ 文件导致链接冲突，保留原文件。
- UART 定向 Verilator 仿真通过，检查禁用时 TX 空闲高电平及地址译码，并与启用配置对照。
- Gowin V1.9.11.03 Education 在独立构建目录完成综合、布局布线和位流生成。
- 此次 Logic 4246/4608，寄存器 2736，BSRAM 10/10。V3.1.2 对照构建为 Logic 4418/4608、寄存器 2822、BSRAM 10/10。差值为 172 Logic、86 寄存器，包含综合优化影响。
- PHY Fmax 86.918 MHz，system 54.631 MHz，PPU 7.090 MHz。全局仍有 682 个 setup、0 个 hold 违例端点，尚未完成时序签核。
- 未上板验证。未覆盖发布位流。

构建目录 `build/uart_trim_20261222_110031/NES_TangNano4K`，位流 SHA256 `91AD546772ABC4AA90EE6EF3D45481CACDB54CA2A64CD1375FB6DB222F68F211`。
