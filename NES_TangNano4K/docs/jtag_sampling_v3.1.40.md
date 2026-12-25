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
