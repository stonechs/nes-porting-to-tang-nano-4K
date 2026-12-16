# Tang Nano 4K NES V2.0.3 候选构建

此候选版本在 V2.0.2 Simple2x 行缓冲修正上，关闭 USER1 的可选运行时诊断元数据读回，以减少 FPGA 逻辑。V2.0.1 实板验证包和 V2.0.2 候选包均保留。

## 变更与 USER1 地址

- 关闭只读诊断地址 `0x12008`–`0x1201c`，包括 HyperRAM 等待统计及 CPU/PPU 快照。
- 保留 `0x12000` mapper flags、`0x12004` ROM-valid 元数据和 PRG/CHR ROM 加载地址空间。
- 保留 USER1 虚拟手柄命令 `0x07`。PC 虚拟手柄、ROM 加载脚本及其 D2XX/JTAG 依赖与 V2.0.2 相同。

## 文件

- `NES4K_V2.0.3.fs`：本次 Gowin EDA 构建位流。
- `virtual_controller.py`：PC 键盘虚拟手柄。
- `load_rom_user1.py`：USER1 ROM 加载与回读工具。
- `tangnano4k_d2xx_user1_scan.py`、`tangnano4k_gpio_jtag_loopback.py`：加载工具依赖模块。

## 验证

- Verilator 关闭诊断配置仿真通过，且默认开启诊断的桥接测试仍通过。
- `NES_TangNano4K/test.ps1` 全套专项回归通过。
- Gowin 综合、布局布线、STA 和位流生成完成。
- 相比 V2.0.2：逻辑资源减少 108，CLS 减少 5，BSRAM 不变。全局 setup 端点数 1122→1118，hold 端点数 9→7；具名时钟表仅列出 `clk_hyperram_user` 的 −0.103 ns/1 setup 端点。STA 警告和计数口径说明见 `BUILD_VERIFICATION.md`。
- 尚未对 FPGA 下载或实板验证。
- SHA256：`DA0276C503E29D20A051CAC57BD834AC402B763E5C76110756B3DBE4D10DD360`

使用 Gowin Programmer 执行 **SRAM Program and Verify**。ROM 与虚拟手柄的启动方式见 [V2.0.2 README](../V2.0.2/README.md)。
