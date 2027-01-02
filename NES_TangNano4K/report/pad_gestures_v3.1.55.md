# V3.1.55 双击保持方向、三击换向与 3 秒长按

2027-01-02，基线 [V3.1.54](pad_gestures_v3.1.54.md)（`8d4ecaa`）。[按键说明](../docs/flash_boot.md) · [RTL](../NES/fpganes/src/NES4KJoypadPort.v)

## 手势识别

左右两颗按键分别控制水平和垂直方向，初始向左、向上。每组用两位 `taps` 记录已经完成的短按次数，替代原来的 `pending` 和 `second`。复用原有 60 Hz 帧脉冲和两级同步器，未加消抖。

| 操作 | FPGA 行为 |
| --- | --- |
| 首次按下 | 左键 A，右键 B。按满 180 帧改为 Start 或 Select |
| 首次不足 18 帧就松开 | 允许在接下来的 18 帧内再次按下 |
| 第二次按住满 9 帧 | 输出记住的方向，松开后结束手势。一直按住也不会触发 Start 或 Select |
| 第二次未满 9 帧就松开 | 在接下来的 18 帧内第三次按下时切换并输出相反方向，松开后保持新的方向选择 |
| 松开间隔达到 18 帧 | 清除短按次数，方向选择保持不变 |
| 两颗实体键重叠按满 600 帧 | 复位回菜单，持续按住不重复触发 |

三击前两次短按会发出 A 或 B。第二次按住约 150 毫秒就已经进入方向控制，此后松开再按会开始新手势。两次松开与下一次按下的间隔都要小于约 300 毫秒。复位、游戏加载和主机接管清除方向记忆。

手势结果仍与 PC 状态按位或后写入 `virtual_pad_state`。菜单和游戏使用相同的 `$4016` 接口。重新运行 `tools/flash/build_boot.ps1` 后，启动 ROM 与 V3.1.54 的二进制 SHA256 相同。菜单删除仍用 A+B，全部松开后单独按下并松开 A 确认。

## 资源与时序

用 Gowin V1.9.11.03 Education 运行 `./build.ps1`，完成综合、布局布线、STA 和位流生成。以下为整机布线报告。

| 指标 | V3.1.54 | V3.1.55 | 变化 |
| --- | ---: | ---: | ---: |
| Logic | 3,220 | 3,182 | −38 |
| LUT | 3,069 | 3,031 | −38 |
| ALU | 151 | 151 | 0 |
| Register | 1,835 | 1,835 | 0 |
| CLS | 2,059 | 2,059 | 0 |
| BSRAM | 10 | 10 | 0 |

综合层次报告中，`virtual_pad` 本层从 31 降至 28 LUT，两个方向模块各从 12 增至 16 LUT。手柄子树合计从 55 增至 60 LUT，仍用 17 ALU、46 FF。整机 LUT 的变化还包括其他模块的映射差异。

PPU 时钟目标 5.357 MHz，报告 Fmax 10.153 MHz。全局 STA 仍有 614 个 setup、0 个 hold 违例端点，未完成时序签核。SDC 和引脚约束未修改。

位流 `build/V3.1.55/impl/pnr/NES4K.fs`，UserCode `0x00000438`，SHA256 为 `463c355951df88dad8ab4ebd2ddccc2b5d2132ba79918274722e262f1b368bee`。

## 验证

- [手柄测试](../tests/nes4k_virtual_controller_tb.sv)经 Icarus 和 Verilator 验证通过。覆盖双击重复、三击换向和切回、左右独立、第二次按下 8/9 帧、间隔 17/18 帧、长按 179/180 帧、方向长按、双键复位、JTAG 合并与串行锁存。
- Python 3.12 运行 `tests/test_virtual_controller.py`，5 项通过。
- [6502 菜单仿真](../tests/flash_boot_tb.sv)的常规启动、删除默认游戏、删除最后一个游戏共 3 项通过。常规用例检查光标从索引 8 连续上移至 7、6，三击换向至 7，再次双击至 8。左键双击持续 200 帧未启动，单次长按至第 180 帧才发出 Start。日志在 `build/V3.1.55/flash-regression/`。

## 实板验证

2027-01-02，Tang Nano 4K（GW1NSR-4C，ID `0x0100981B`）。使用提交 `ae6b76c` 对应的 V3.1.55 位流。V3.1.56（`f549457`）仅更新 PC 虚拟手柄，沿用这一位流。

1. **易失 SRAM**。Gowin Programmer 执行 SRAM Program and Verify，校验通过。UserCode 为 `0x00000438`，JTAG 确认进入菜单。
2. **外置游戏 Flash**。6502 识别到 PUYA P25Q32H（JEDEC `85 60 16`）。确认游戏区为空后，将 `mario.NES`、`pig.NES` 分别写入 1、2 号槽。写入后独立回读两个完整槽镜像，各 41,216 字节，逐字节比对通过。其他槽头及默认目录记录保持不变，默认游戏仍为 3 号槽 Balloon。
3. **FPGA 片内配置 Flash**。Gowin Programmer 通过 FT2CH 通道 0、2.5 MHz 执行 embFlash Erase,Program,Verify，校验通过。随后执行 Reprogram 从片内 Flash 重新加载，读回 UserCode `0x00000438`、状态码 `0x0001B020`。JTAG 返回 `flags=0x20000000`、`menu=True`，确认进入菜单。

编程及重载日志在 `build/V3.1.55/board/`，外置游戏 Flash 的安装及回读日志在 `build/V3.1.56/board/`。本次未做物理断电重启测试，也未直接测量板载按键手势。
