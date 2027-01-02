# Tang Nano 4K NES 虚拟手柄设计方案

日期：2026-12-15
目标版本：V2.0.1
状态：RTL、PC 工具和定向仿真已实现；Gowin 构建通过。2026-12-15 已在 Tang Nano 4K 上 SRAM 下载并由用户确认 pig.NES 虚拟手柄功能正常。

## 1. 目标

通过电脑键盘控制 NES Player 1。PC 工具把当前按键状态编码后，经 Tang Nano 4K 板载 FTDI/JTAG 和 USER1 接口发送给 FPGA。FPGA 将该状态保存在一个独立的 8 位虚拟手柄寄存器中，NES 顶层在手柄锁存时采样该寄存器。

输入只在按键状态变化时通过 JTAG 发送。FPGA 不读取键盘，也不将虚拟手柄状态写入 PRG/CHR 内容或 HyperRAM 游戏地址空间。CPU、PPU 和 Mapper 无需为此增加逻辑。

## 2. 键位映射

NES 手柄串行位序如下，位图中 1 表示该键按下，0 表示松开。

| 位 | NES 按键 | PC 键盘 |
|---:|---|---|
| 0 | A | Z |
| 1 | B | X |
| 2 | Select | 空格 |
| 3 | Start | Enter |
| 4 | 上 | ↑ |
| 5 | 下 | ↓ |
| 6 | 左 | ← |
| 7 | 右 | → |

例如，按住 ↑、右和 Z 时，寄存器位图为 `0x91`。松开 Z 后，PC 端发送完整的新状态 `0x90`。两个方向或多个动作键可以同时按下。

## 3. 数据流

```mermaid
flowchart LR
    K[PC 键盘] --> P[Python 输入工具]
    P -->|USER1 按键状态命令| J[USER1 命令接收器]
    J -->|系统时钟域更新| R[8 位虚拟手柄寄存器]
    R --> M[NES 手柄锁存值]
    M --> S[$4016 串行读取]
    S --> C[NES 游戏逻辑]
```

PC 工具可以每隔几毫秒检查本机键盘状态，但只有新状态和上次状态不同时才发送 JTAG 命令。这里的本机检查不代表持续向 FPGA 传输数据。

## 4. JTAG 命令建议

当前 USER1 使用 33 位 token。最高位区分控制 token，控制 token 中包含 8 位操作码和 24 位参数。现有操作码 `0x01` 至 `0x06` 已用于地址、读写模式、服务暂停和结束标记。实现使用专用操作码 `OP_SET_PAD_STATE = 0x07`。

命令格式建议如下。

| 字段 | 内容 |
|---|---|
| `token[32]` | 控制 token 标志，设为 1 |
| `token[31:24]` | `OP_SET_PAD_STATE`，值为 `0x07` |
| `token[23:16]` | 保留，发送 0 |
| `token[15:8]` | 保留，发送 0 |
| `token[7:0]` | Player 1 按键位图 |

命令处理器在系统时钟域收到并确认 token 后，将 `token[7:0]` 原子写入虚拟手柄寄存器。寄存器复位值为 `8'h00`。PC 端发送完整状态，因此每条命令都能独立说明八个键的按下和松开情况。命令处理位于 USER1 token 接收器，手柄状态不进入 Wishbone ROM 数据事务。

USER1 现有 ROM 路径继续用其地址和数据命令。手柄命令通过独立操作码区分，所以不需要为手柄数据分配 ROM 地址，也不需要把它送入 ROM 桥的 PRG/CHR 地址译码。实现时需要将手柄状态输出从当前启用的系统时钟 USER1 命令接收路径，经 JTAG 模块接口传到 NES 顶层。异步 TCK 备用路径也应保持接口定义一致，避免更改配置后漏掉该命令。

如果之后需要从 PC 端读回按键状态，可以增加专门的状态响应；第一版可以通过测试用的 USER1 诊断状态实现验证，避免把生产按键命令与 ROM 数据读取混在一起。

## 5. NES 手柄接入点

当前 `NES_TN4K.v` 已有手柄输入快照 `joypad_bits` 和移位逻辑。CPU 对 `$4016` 的访问会驱动 strobe 与手柄时钟，NES 核心按照标准位序依次读取 A、B、Select、Start、上、下、左、右。

顶层保留 8 位手柄采样值。默认的 btn_nes 为零，可选 USB 手柄启用时由该接口提供状态。

```verilog
wire [7:0] controller1_live =
    btn_nes | virtual_pad_state;
```

在现有 strobe 锁存位置，把 `joypad_bits` 载入 `controller1_live`。随后保留已有的移位过程。这样 JTAG 状态在一次手柄读取过程中变化时，不会改变正在移出的快照，只会在下一次 NES 锁存手柄时生效。

V3.1.55 的 [NES4KVirtualPad](../NES/fpganes/src/NES4KJoypadPort.v) 在 FPGA 中识别板载按键手势。每个 PPU 时钟将识别出的 8 位状态和 USER1 保存的 PC 状态按位 OR，整体写入 `virtual_pad_state`。松开任一来源的按键不会清除另一来源仍按住的同名键。菜单和游戏只通过 `$4016` 读取同一份手柄快照，无法区分来源。

两级寄存器同步低有效输入，不做消抖。两个 `NES4KPadAxis` 分别保存短按次数和方向，使用同步到 PPU 域的 60 Hz HDMI 帧脉冲。首次按下不足 18 帧，每次松键间隔不足 18 帧。第二次按住满 9 帧输出当前方向，松开结束手势。若第二次不足 9 帧就松开，第三次按下时翻转并输出新方向。已识别的方向优先于长按，单次按住满 180 帧才转为 Start 或 Select。组合变化时清零长按计数。两颗实体键连续重叠 600 帧产生一次硬件复位请求。PC 的 A+B 组合只产生手柄输入，不复位。详见[操作说明](flash_boot.md)。

## 6. PC 工具行为与按键状态

PC 工具实现于 `tools/virtual_controller.py`，使用 Python 标准库 Tkinter 和 Windows D2XX API。状态流转如下。

1. 打开工具后先向 FPGA 发送全松开的 `0x00`，建立已知初始状态。
2. 检查键盘焦点窗口中的映射键，生成 8 位当前状态。
3. 当前状态与已发送状态不同时，发送一条完整状态命令并更新本地已发送值。
4. 窗口失去焦点或工具正常退出时发送 `0x00`。
5. 工具重新连接 JTAG 时重新发送 `0x00`，之后再接受键盘输入。

采用“只在变化时发送”时，若进程突然崩溃、USB 线拔出或最后一条松开命令未送达，FPGA 会继续保留最后一次收到的状态。失焦释放和正常退出释放可处理常见情况，进程崩溃无法主动发送命令。若需要覆盖这种异常，需增加 JTAG 心跳和 FPGA 超时清零。心跳会产生定期 JTAG 流量，与严格的变化触发策略不同，可作为后续可选增强。

键盘监听限定在虚拟手柄小窗口获得焦点时，只跟踪上述八个键。工具需要 Windows Python、Tkinter 和 Gowin Programmer 随附的 `ftd2xx.dll`。

从 V3.1.56 起，双击 [virtual_controller.pyw](../tools/virtual_controller.pyw) 可直接打开手柄窗口。它调用同目录的 [virtual_controller.py](../tools/virtual_controller.py)。也可从仓库根目录运行 `py -3.12 .\NES_TangNano4K\tools\virtual_controller.py --channel 0`。脚本会在连接 JTAG 前交给同一 Python 安装目录下的 `pythonw.exe`，保留 `--channel` 和 `--ftd2xx` 参数，已有终端可以继续使用。连接失败时弹窗显示原因。Windows 双击 `.py` 时可能在脚本开始执行前短暂显示控制台，使用 `.pyw` 可避免。

## 7. 建议的验证

### 仿真

- 复位后寄存器为 `0x00`。
- 发送 `0x91` 后寄存器更新为 `0x91`，再发送 `0x90` 后 Z 位清零。
- 连续发送方向键和动作键组合，验证位序没有反转。
- 在 NES strobe 锁存前后更新寄存器，确认当前一轮串行读值保持不变，下一次锁存才采用新状态。
- 对 `$4016` 连续读取 8 位，确认输出依次对应 A、B、Select、Start、上、下、左、右。
- 复位和 PC 工具主动清零后，NES 读到全松开状态。
- 确认虚拟手柄可独立控制 Player 1，Player 2 保持零输入。

### 实板

先构建 V2.0.1 测试位流并下载到 SRAM，确认 JTAG 状态命令能够更新寄存器，再用控制器读回诊断或实际游戏行为验证按键。分别测试每个键、多个方向组合、按住和释放、失去焦点清零及正常退出清零。最终再测 Mario、pig 和 balloon 的菜单操作。

### 验证边界

2026-12-15 的 Python 按键映射和命令编码单元测试 5 项通过。Verilator 联合仿真覆盖 JTAG `0x07` 状态更新、ROM 总线隔离、板载与虚拟按键合并、锁存稳定性和 NES 串行位序。现有 `test.ps1` 专项回归通过。Gowin EDA V1.9.11.03 Education 完成综合、布局布线、STA 和位流生成。详细资源及 STA 结果见 [构建验证记录](../report/BUILD_VERIFICATION.md)。

2026-12-15 新构建位流 `F62AC8556ED79CF805C8352D67B6ECA9CB74F2FD85338EB9BAF29CF8C97F23A7` 在 Tang Nano 4K 上 SRAM Program and Verify 通过，User Code `0x0000C5CA`；用户确认虚拟手柄控制 pig.NES 正常。之后 Mario USER1 载荷回读通过。加载日志和交付文件见 `dist/V2.0.1/` 及 [构建验证记录](../report/BUILD_VERIFICATION.md)。这不是整机 STA 签核；Mario 画面和完整按键覆盖仍待用户实测。

## 8. 预期改动范围

实现时预计修改以下组件。

- `NES/fpganes/src/jtag_loader/jtag_user1_word_loader_sync_ip.v`，识别新的手柄状态操作码并生成系统时钟域状态输出。
- `NES/fpganes/src/jtag_loader/gw_jtag_user1_word_loader.v` 及必要的备用接收实现，传递状态接口。
- `NES/fpganes/src/NES_TN4K.v`，接收寄存器并并入控制器输入锁存值。
- `tests/`，新增 JTAG 状态命令和 NES 手柄串行读取测试。
- 单独的 PC Python 工具及其使用说明。

此功能无需修改 `cpu.v`、`ppu.v` 或 `nes.v` 的游戏逻辑。完成后版本号建议按工程约定从 V2.0.1 起递增。
