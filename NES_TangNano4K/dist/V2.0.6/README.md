# Tang Nano 4K NES V2.0.6 候选构建

V2.0.6 在 V2.0.5 基础上为已确认的 PPU CHR BSRAM 写数据路径加入窄范围多周期约束。RTL 未修改；约束用于表达 CHR 写请求在 `clk_system` 第一次采样后排队、第三次采样边沿提交的协议。其他跨时钟路径仍参与 STA。

## 文件

- `NES4K_V2.0.6.fs`：Gowin EDA V1.9.11.03 Education 构建位流。
- `virtual_controller.py`：PC 键盘虚拟手柄。
- `load_rom_user1.py`：USER1 ROM 加载和回读工具。
- `tangnano4k_d2xx_user1_scan.py`、`tangnano4k_gpio_jtag_loopback.py`：加载工具依赖模块。

## 验证

- `run_chr_write_window_tb.ps1` 通过：多个请求相位下，PPU CHR 写在第三个 `clk_system` 采样边沿提交；JTAG 写保持立即生效并具有优先级。测试台在请求期间保持地址和数据稳定，真实 PPU RTL 的全周期波形稳定性尚未由该测试直接覆盖。
- Gowin STA 的 Timing Exceptions Report 确认 PPU 到 CHR BSRAM `DI[*]` 的 setup 3 / hold 2 约束命中，代表路径 slack 为 +63.335 ns。
- 全局摘要为 990 setup、19 hold 违例端点。其他跨域时序仍需核实；未完成时序签核。
- 未进行实板下载验证。
- SHA256：`2F18BC69230332900A46155960C12AA1F864C8C0893C01634963A295E722936C`

烧录时使用 Gowin Programmer 的 SRAM Program and Verify。ROM 和虚拟手柄用法见 [V2.0.5 README](../V2.0.5/README.md)。
