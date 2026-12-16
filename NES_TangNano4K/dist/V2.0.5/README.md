# Tang Nano 4K NES V2.0.5 候选构建

V2.0.5 将剩余纯诊断采集也纳入 `NES_4K_ENABLE_DIAGNOSTICS`，使默认构建在 RTL 编译阶段就不包含这些探针。V2.0.4 及此前候选包保持不变。

## 本次宏隔离

- NES OAM DMA 时序和数据捕获、HyperRAM 核心读探针、`$F8` blargg 结果、PPUMASK 写计数及 sprite 测试状态采集。
- PPU 帧级 sprite 统计、目标窗口探针及调试状态输出。
- 已有的 CPU commit、HyperRAM wait、DMA pause 统计、HyperRAM 请求探针、USER1 快照/读回和 HDMI 诊断叠加。

默认构建不定义宏；仿真专项脚本根据需要定义宏。宏关闭时这些探针输出为零。NES CPU/PPU/HyperRAM 正常功能和 sprite-0 hit、overflow 行为保留。

V2.0.4 的宏关闭综合已优化掉未连接的诊断逻辑，因此本次资源数据没有继续下降。本次改动明确将这些逻辑从 RTL 编译路径隔离，避免依赖综合器删除无 fanout 逻辑。

## 文件

- `NES4K_V2.0.5.fs`：默认关闭诊断宏的 Gowin EDA V1.9.11.03 Education 构建。
- `virtual_controller.py`：PC 键盘虚拟手柄。
- `load_rom_user1.py`：USER1 ROM 加载与回读工具。
- `tangnano4k_d2xx_user1_scan.py`、`tangnano4k_gpio_jtag_loopback.py`：加载工具依赖模块。

## 验证结果

- `NES_TangNano4K/test.ps1` 全套专项回归通过。
- HyperRAM/OAM DMA 集成仿真宏关闭和开启两种配置均通过；关闭模式检查诊断端口为零，256 个 CPU 采样值与 256 次 DMA 写入/PPU 读取通过。
- 资源：Logic 4068 / 4608（3813 LUT、255 ALU），FF 2628 / 3612，CLS 2268 / 2304，BSRAM 9 / 10。与 V2.0.4 相同。
- STA：978 setup、16 hold 违例端点；报告存在全局与具名时钟统计不一致，以及 TCK 和时钟关系警告。未完成时序签核。
- 未进行实板下载验证。
- SHA256：`3821A417CE4079A8D4C10FA24C6B4773A9EDF7C82AF229BBE1ECC1132FF73951`

烧录时使用 Gowin Programmer 的 SRAM Program and Verify。ROM 和虚拟手柄使用方式见 [V2.0.4 README](../V2.0.4/README.md)。
