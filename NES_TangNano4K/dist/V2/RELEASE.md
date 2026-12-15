# V2 正式发布

V2 对应经过实板验证的 V1.0.120。发布位流保持原始字节，SHA256 为
`37C2DDCBF3CF96E492800F263C1886F43A8F96FB1FEF03C38939943DF20804FC`。

## 实现

- 名称表 BSRAM 使用 PPU 下降沿访问，PPU 在上升沿取数。
- CHR RAM 和 USER1/JTAG 加载保留原有连接。
- PPU 时钟由 75 MHz 用户时钟整数 /14 得到，约 5.357 MHz。
- Gowin 工程继续使用 V1.0.120 的 CST、SDC 文件，保留原构建配置。

## 验证

- Verilator 定向测试通过 2048 次名称表写入、PPUDATA 缓冲读、1906 次背景图块和 1905 次属性取数。
- PPUDATA 压力测试覆盖 14 个启动偏移，HyperRAM/本地 RAM 测试通过。
- Gowin EDA V1.9.11.03 完成综合、布局布线、STA 和位流生成。
- 名称表双向半周期 setup slack 分别为 +22.939 ns、+80.780 ns。
- 实板 SRAM Program and Verify 成功，User Code `0x00009FCD`。
- Mario、pig、balloon 的 USER1 全量回读均为 18,434 words，用户确认三个游戏画面正常。

## 限制

整机 STA 仍有 `clk_system` 的 setup 违例，TCK 与通用时钟布线警告仍需关注。游戏验证不等于整机时序签核。没有写入 Flash。
