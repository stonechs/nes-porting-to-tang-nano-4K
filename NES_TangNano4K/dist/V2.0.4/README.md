# Tang Nano 4K NES V2.0.4 候选构建

本版本将 4K 移植中的统计探针和运行时诊断硬件置于 `NES_4K_ENABLE_DIAGNOSTICS` 编译宏之下。默认发布构建不定义该宏，调试构建可定义它恢复诊断。

## 宏控制范围

- `nes.v`：HyperRAM 请求观测探针，以及按 PPU 帧统计的 CPU commit、HyperRAM 等待和 DMA 暂停计数。
- `NES_TN4K.v`：HyperRAM 访问计数、USER1 CPU/PPU/统计快照读回和 HDMI 诊断叠加层。
- 默认关闭时，诊断输出接常量零；NES CPU、PPU、HyperRAM 正常读写和握手逻辑保持工作。

仓库根目录的上游基础 `nes.v` 不含上述移植统计；原始 Hi631 4K 开发工程已有统计代码但未隔离。V2.0.4 为已有统计添加可编译开关。

## 文件

- `NES4K_V2.0.4.fs`：Gowin EDA V1.9.11.03 Education 默认关闭诊断宏的构建结果。
- `virtual_controller.py`：PC 键盘虚拟手柄。
- `load_rom_user1.py`：USER1 ROM 加载与回读工具。
- `tangnano4k_d2xx_user1_scan.py`、`tangnano4k_gpio_jtag_loopback.py`：加载工具依赖模块。

## 验证

- `NES_TangNano4K/test.ps1` 专项回归通过。
- HyperRAM/OAM DMA 集成仿真在宏开启配置通过，检查了 256 个 CPU 采样字节。
- 默认宏关闭构建通过。逻辑 4068 / 4608，寄存器 2628 / 3612，CLS 2268 / 2304，BSRAM 9 / 10。
- STA 全局计数为 978 setup、16 hold 违例端点；报告存在全局与逐时钟统计不一致，以及 TCK 未约束和时钟关系警告。未完成时序签核。
- 未进行实板下载验证。
- SHA256：`7F7C9BEC710F24927DC20F8795F7B612119F0B55BDAB5F15789E25340B2C365E`

烧录时请使用 Gowin Programmer 的 SRAM Program and Verify。ROM 加载与手柄操作说明见 [V2.0.3 README](../V2.0.3/README.md)。
