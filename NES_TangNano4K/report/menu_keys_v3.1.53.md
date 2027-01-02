# V3.1.53 板载菜单按键与虚拟手柄

2027-01-01，基线 V3.1.52（`207f6e3`）。[使用说明](../docs/flash_boot.md) · [手柄接口](../docs/virtual_controller_design.md)

## 操作

元件面朝上，USB-C 在上，HDMI 在下。[Sipeed 按键示例](https://github.com/sipeed/TangNano-4K-example/blob/main/key_blink/src/key_blink.cst)、[工程管脚约束](../NES/fpganes_4k/src/NES_TN4K_V1_0_120.cst)和本次布线的 `NES4K.pin.html` 一致。两个输入均在 Bank 3，使用 LVCMOS18 和内部上拉，低电平有效。

| 按键 | 引脚 | 游戏选择菜单 | 游戏中 |
| --- | --- | --- | --- |
| 左键 USR_KEY_2 | 15，IOB5A | Start，启动高亮游戏 | 复位回菜单 |
| 右键 USR_KEY_1 | 14，IOB4B | Down，光标向下一项，末项回首项 | 无操作 |

## 输入路径

[NES4KVirtualPad](../NES/fpganes/src/NES4KJoypadPort.v) 在 PPU 时钟域用两级寄存器同步板载键。菜单中左键置位 `0x08`，右键置位 `0x20`，与 JTAG 保存的按键状态按位 OR 后整字写入 `virtual_pad_state`。这样两种输入可以同时按住同一键，松开其中一个仍保留另一个。原有手柄端口在 strobe 时锁存 8 位快照，随后按 NES 位序串行输出。

两级同步之后一拍更新手柄寄存器。无消抖、帧计数或脉冲展宽。菜单仍按帧轮询，持续按住时只响应一次，短于轮询间隔的点按可能被漏读，机械抖动也可能被读成再次按下。左键用于启动游戏，不会产生删除确认需要的 A 键。

游戏中的左键由虚拟手柄模块单独发出返回菜单请求。[Flash 启动模块](../NES/fpganes/src/NES4KFlashBoot.v)不再直接接收按键引脚或帧脉冲。复制、擦写服务和主机 HOLD 期间禁止板载操作。切换状态时，按住的键需要松开一次才能再次生效。6502、菜单程序、JTAG 协议和 ROM 格式均未修改。两版 `boot.bin` 和 `service.bin` 分别逐字节一致。

## 构建与时序

在 4K 工程目录用 Gowin V1.9.11.03 Education 运行 `./build.ps1`，综合、布局布线、STA 和位流生成完成。各项数据来自 `build/<版本>/impl/pnr/`。

| 指标 | V3.1.52 | V3.1.53 | 变化 |
| --- | ---: | ---: | ---: |
| Logic | 3,108 | 3,112 | +4 |
| LUT | 2,977 | 2,981 | +4 |
| ALU | 131 | 131 | 0 |
| Register | 1,793 | 1,803 | +10 |
| CLS | 2,032 | 2,033 | +1 |
| BSRAM | 10 | 10 | 0 |
| STA setup / hold 违例端点 | 371 / 0 | 348 / 0 | −23 / 0 |

综合层次中 `virtual_pad` 使用 10 LUT、14 FF，包含 4 位同步、2 位松开检测和 8 位手柄状态。`flash_boot` 本层从 18 LUT、8 FF 降至 14 LUT、4 FF。整机布线结果包含其他模块映射的变化。PPU、HyperRAM 用户和像素时钟的域内 Fmax 分别为 9.719、82.955 和 55.746 MHz。全局 STA 尚未签核。

## 验证

- Icarus 和 Verilator 均通过 [虚拟手柄测试](../tests/nes4k_virtual_controller_tb.sv)。只保持一个时钟周期的右键脉冲在寄存器中保留一个周期。检查了 JTAG 与板键同按、独立松开、读到一半更新按键、主机 HOLD 及第二手柄状态。
- [6502 启动仿真](../tests/flash_boot_tb.sv)用板载右键从第 9 项回到第 1 项，保持期间无重复，松开再按进入第 2 项。虚拟手柄向上回到第 9 项后，板载左键启动槽 63。按住左键跨越游戏复制、游戏中按右键、从游戏返回菜单时保持左键，均未引起额外启动或复位。
- Python 3.12 的虚拟手柄 5 项和 Flash/加载工具 33 项单元测试通过。
- 2027-01-02 完成 Verilator 回归。用 `tests/run_flash_tb.ps1` 的参数分别编译两个顶层，将 7 个启动用例分进程并行运行，再运行 6502 Flash 服务用例。全部日志都有 PASS 和正常结束记录。覆盖 MMC1、UxROM、异常续槽拒绝、删除取消、删除默认项和最后一项、双槽擦除、JTAG 接管及服务读写。擦写测试只作用于仿真模型。
- 实板通过 Gowin Programmer 的 SRAM Program and Verify。位流 `build/V3.1.53/impl/pnr/NES4K.fs` 的 SHA256 为 `2a5337a4bc2af3f1689f19023a38a1ea7904c95b7aa4c96744e3c5b707c14ac7`。User Code 为 `0x0000D4E1`，JTAG 回读 `flags=0x20000000, valid=False`，已进入菜单。此次未写入配置 Flash 或游戏 Flash。未直接观测实体按键电平和对应画面变化。
