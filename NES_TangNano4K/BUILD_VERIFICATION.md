# V2 合入后验证

2026-12-14 在 `D:\2026work\hi631nes` 下对独立的 `NES_TangNano4K` 工程执行构建和专项回归。

## 构建

- Gowin EDA V1.9.11.03 Education 完成综合、布局布线、静态时序分析和位流生成。
- 逻辑资源 4401 / 4608，BSRAM 9 / 10。
- `clk_system` 仍有 3 个 setup 违例端点，TNS 为 -2.533 ns。报告仍包含 TCK 未约束和时钟关系警告。
- 本次生成的 `NES/fpganes_4k/impl/pnr/NES4K.fs` SHA256 为 `798B395C749458B70D6AAA1C7E6591F05E89AEBDE463DDC6D8F62E827BC2AA7E`。
- 原发布位流 `dist/V2/NES4K_V2.fs` SHA256 为 `37C2DDCBF3CF96E492800F263C1886F43A8F96FB1FEF03C38939943DF20804FC`。重新构建的位流与原发布位流字节不同，尚未对新位流进行实板验证。

## 仿真

`test.ps1` 退出码为 0。名称表测试覆盖 2048 次写入，PPUDATA 测试覆盖 14 个启动偏移，CHR/JTAG 写入窗口测试及 HyperRAM CPU burst、本地 CHR/VRAM 测试均通过。

本次未写入 FPGA。原 V2 发布位流的实板验证记录见 `dist/V2/RELEASE.md`。

## 2026-12-15 虚拟手柄开发验证

- 新增 USER1 `0x07` 按键状态命令和 NES 手柄串行端口模块，PC 工具按按键状态变化发送完整位图。
- Python 单元测试 5 项通过。JTAG `0x07` + joypad 仿真通过，覆盖状态寄存器更新、无 ROM Wishbone 周期、读操作期间快照稳定、下一轮锁存更新及 A/B/Select/Start/上/下/左/右位序。
- `test.ps1` 完整专项回归通过，包含名称表、PPUDATA、CHR/JTAG 写入窗口和 HyperRAM。
- Gowin EDA V1.9.11.03 Education 综合、布局布线、STA 和位流生成成功。逻辑资源 4441 / 4608，CLS 2293 / 2304，BSRAM 9 / 10。
- STA 中 `clk_system` 本次没有 setup 违例端点。报告显示 `clk_hyperram_user` setup TNS 为 −273.823 ns，186 个违例端点，报告最大频率 64.433 MHz，低于 75 MHz 目标。TCK 未约束和时钟关系警告仍在。此结果未完成时序签核。
- 新生成的 `NES/fpganes_4k/impl/pnr/NES4K.fs` SHA256 为 `F62AC8556ED79CF805C8352D67B6ECA9CB74F2FD85338EB9BAF29CF8C97F23A7`。正式发布位流 `dist/V2/NES4K_V2.fs` 保持原 SHA256 `37C2DDCBF3CF96E492800F263C1886F43A8F96FB1FEF03C38939943DF20804FC`。
- 本次未将新位流下载到 FPGA。新位流和键盘控制仍需实板验证。

## 2026-12-15 V2.0.1 虚拟手柄实板验证及交付

- 将本次构建位流下载到 Tang Nano 4K 的易失 SRAM，Gowin Programmer `SRAM Program and Verify` 成功，User Code `0x0000C5CA`。未写 Flash。
- 加载 `pig.NES` 后 USER1 全量回读 18,434 个 32 位字通过。用户确认虚拟手柄控制正常。
- 切换 Mario 时，首次 USER1 写入遇到 `OVERFLOW, BUSY`，重下同一 SRAM 位流后 Mario 载荷写入和 18,434 字全量回读通过。ROM 加载时间 4.493 秒。当前板上为 V2.0.1 + Mario；用户尚未确认 Mario 画面行为。
- 交付件集中于 `dist/V2.0.1/`：位流、`virtual_controller.py`、`load_rom_user1.py` 及其两个 D2XX/JTAG 依赖模块和使用说明。旧 V2 发布位流未修改。
- V2.0.1 位流 SHA256：`F62AC8556ED79CF805C8352D67B6ECA9CB74F2FD85338EB9BAF29CF8C97F23A7`。
- ROM 加载记录：`work/virtual_controller_board_test/pig_user1_load.log`、`mario_user1_load_recovered.log`。上述 `.bin` 是 USER1 专用 ROM 载荷，不是标准 `.NES` 文件。
- 实板按键结果来自用户对 pig.NES 的确认；本次没有逐键采集诊断。STA 仍有 `clk_hyperram_user` 汇总负 slack，具体路径尚未确认，未完成时序签核。
