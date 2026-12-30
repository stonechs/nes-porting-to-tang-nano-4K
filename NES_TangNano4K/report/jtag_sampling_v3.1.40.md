# V3.1.40 USER1 两级采样恢复

2026-12-25，在 V3.1.39（`f607083`）基础上，将 `jtag_user1_word_loader_sync_ip.v` 的 TCK、TDI、Capture/Shift、Update、USER1 选择恢复为 V3.1.31 的两级采样。边沿检测保留 TCK 历史位。CPU 微码和加减法优化、RAM 控制、HyperRAM PHY、时钟与约束保持原样。

V3.1.39 的 Mario 首字回读失败。恢复采样后回读通过，支持采样路径变化与故障相关的判断。重新布局布线也会改变物理延迟，尚未独立测量亚稳态或定位具体错误信号。

## 验证

- USER1 忙保护、USER2 128 状态、PRG 32 位读写专项仿真通过。
- Compact HyperRAM 仿真通过，97 次读、192 次写、3 次 CR0，读 ACK 23 个用户周期。集成测试覆盖 USER1 PRG 71 字和 DMA 256 字节，未观察到错过采样机会。
- Gowin V1.9.11.03 Education 综合、布线、STA 和位流生成完成。Logic 2815/4608，2704 LUT、111 ALU、1672 FF、1964 CLS、9/10 BSRAM。STA 有 276 个 setup、0 个 hold 违例端点，尚未完成时序签核。
- 位流 `NES/fpganes_4k/impl/pnr/NES4K.fs`，SHA256 `A32A8F5CA7D527DD24A4220F0AA9B64074844ED8423328C7C6D23CED1808B5E4`。GW1NSR-4C SRAM Program and Verify 成功，未写 Flash。
- 原有 `mario.NES` 经 USER1 加载，18434 个字全量回读一致。HOLD `0x10`、WRITE `0x30`、READBACK `0x10`、RESUME `0x00`。标称 TCK 1 MHz，物理频率未测量。画面、声音和手柄操作仍待确认。

加载日志保存在本地 `NES/fpganes_4k/impl/cpu39/board_v3140_mario.log`。

## 2026-12-30 主线复核

合入实验分支提交 `61006f4`，保留原版 CPU、PPU、HDMI 和 USER1 实现。上文的待确认项为 12 月 25 日首次下载时的状态。随后用户确认 Mario 进入游戏后有声，三款游戏的实板采集见[12 月 29 日记录](../docs/project_status.md)。

在主线目录执行 `build.ps1`，Gowin EDA V1.9.11.03 Education 完成综合、布局布线和位流生成。布线后为 2,815/4,608 Logic（2,704 LUT、111 ALU）、1,672 FF、1,964 CLS、9/10 BSRAM。全局 STA 为 276 个 setup、0 个 hold 违例端点，未完成时序签核。

| 时钟 | 约束频率 (MHz) | 同域 Fmax (MHz) |
|---|---:|---:|
| HDMI 像素 | 25.200 | 62.201 |
| HyperRAM 用户接口 | 75.000 | 85.102 |
| PPU | 5.357 | 11.776 |
| CPU 工作 RAM | 5.357 | 36.836 |
| OAM 与音频共享 RAM | 10.714 | 49.522 |

本次重建 `NES4K.fs` 的 SHA-256 为 `C99A8CF5F75EB85A9FC4CF9D73565B8B9ABC77A3C03F333DDEA9534AC9535C9D`。与上文已上板的实验位流进行字节对比，仅第 19 行的 `//Created Time:` 注释不同。本次未重新上板，未更改发布包。

### 合入后仿真

- 从主线工作目录运行 `test.ps1`，虚拟手柄 Python 测试、33 个专项脚本和共享 OAM、调色板配置下的 NROM 启动测试均通过。另用 Python 自动发现运行全部 6 项单元测试，包含虚拟手柄用例。
- 重新生成微码与可达地址掩码，忽略行尾差异后与 RTL 和参考数据一致。加减法穷举 262,144 组输入全部通过。nestest 对照 5,003 条轨迹，覆盖 149/151 个官方编码，两个自检字节均为零。
- CPU 压力测试完成 2,048 次 RAM 写入和 2,048 次回读，插入 189,969 个等待周期。关闭 DMC 的 DMA 集成测试完成 64 次外存整字读取、256 次 OAM 写入和 256 次 CPU 采样。精灵逻辑的四项等价检查均通过。
