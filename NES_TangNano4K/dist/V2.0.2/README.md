# Tang Nano 4K NES V2.0.2 候选构建

本目录保存 Simple2x 行缓冲映射修正后的构建候选文件。它基于已经实板验证的 V2.0.1，修正每行前两个源像素被映射到行尾的问题。当前包尚未下载到 FPGA，尚无实板画面验证结果。

## 文件

- `NES4K_V2.0.2.fs`：本次 Gowin EDA 构建的位流。
- `virtual_controller.py`：PC 键盘虚拟手柄。
- `load_rom_user1.py`：USER1 ROM 加载与回读校验工具。
- `tangnano4k_d2xx_user1_scan.py`、`tangnano4k_gpio_jtag_loopback.py`：加载工具依赖模块。

## 使用

通过 Gowin Programmer 对位流执行 **SRAM Program and Verify**，不要选择 Flash 操作。ROM 和虚拟手柄的用法见 V2.0.1 的 README。ROM 加载与虚拟手柄共用 JTAG 通道，使用时不要同时运行两个程序。

## 构建与验证

- 定向 Simple2x Verilator 仿真通过：源列 0–255 写入/读取顺序正确，720 个输出列映射单调。
- `NES_TangNano4K/test.ps1` 专项回归通过。
- `NES_TangNano4K/build.ps1` Gowin 综合、布局布线和位流生成通过。
- 资源：逻辑 4486/4608，CLS 2300/2304，BSRAM 9/10。
- STA 报告仍含 1122 个 setup 和 9 个 hold 违例端点，以及 TCK 未约束和时钟关系警告；未完成时序签核。
- 本构建未进行板级下载与画面验证。
- SHA256：`900D7C9A058689B70EFBC4263E23A4D4104384B109F665AD0B1F711737E89775`
