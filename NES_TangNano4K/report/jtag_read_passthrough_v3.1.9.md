# V3.1.9 JTAG 读回透传

基于 V3.1.8（`341e6b3`）。

## 数据与握手

- 删除桥内 32 位 `wb_rdata` 寄存器，PRG、CHR、META 读回通过地址选择的组合逻辑送至 USER1 加载器。
- `prg_req` 从状态译码产生，`wb_ack` 从状态和同步后的 HyperRAM ACK 产生。
- PRG 请求保持到主机采样 ACK 并撤销 `wb_cyc`，随后等待 HyperRAM ACK 撤销。CHR 读端口保持选中至主机完成采样，避免读回前被 PPU 访问覆盖。
- USER1 加载器仍在 Wishbone ACK 时保存读回字，Capture-DR 时将该字装入扫描寄存器。这样可在地址递增及 HyperRAM 后续访问后保持读回结果。直接把 Capture-DR 接到实时总线会改变现有协议语义。
- 保留 Mapper 配置、ROM 有效标记、请求状态、错误状态和 ACK 同步寄存器。配置需要跨事务保存，ACK 同步用于跨域接收。

## Gowin 实测综合与布线

使用 Gowin EDA V1.9.11.03 Education。独立构建目录为 `build/jtag_read_ackfix_20261223`。

| 指标 | V3.1.8 基线 | 本次 | 变化 |
| --- | ---: | ---: | ---: |
| JTAG ROM 桥寄存器 | 74 | 40 | −34 |
| JTAG ROM 桥 LUT | 123 | 106 | −17 |
| 整机 Logic | 4236 | 4183 | −53 |
| 整机 LUT | 3945 | 3892 | −53 |
| 整机 FF | 2585 | 2551 | −34 |
| BSRAM | 10/10 | 10/10 | 0 |
| HyperRAM 参考时钟 Fmax | 76.032 MHz | 79.302 MHz | +3.270 MHz |
| system Fmax | 53.210 MHz | 54.037 MHz | +0.827 MHz |
| PPU Fmax | 6.721 MHz | 6.361 MHz | −0.360 MHz |
| Setup / Hold 违例端点 | 691 / 1 | 729 / 1 | +38 / 0 |

综合、布局布线和位流生成完成。仍有跨时钟时序违例，未完成时序签核，尚未上板验证。

## 仿真

最终 RTL 的 `test.ps1` 全量回归通过。META 专项和 JTAG 经 LiteX 至 HyperBus 的端到端测试通过，8 个字读回零差异。

独立的 ROM reset 测试在基线和本次版本均因 `ROM_VALID` 复位语义冲突失败，该测试未纳入全量套件。另有 `req_source_handoff` 专项因现有层级引用无法展开，未获得运行结果。保留这两项问题待单独处理。

## 实板加载

2026-12-23，测试位流 `build/jtag_read_ackfix_20261223/NES_TangNano4K/NES/fpganes_4k/impl/pnr/fpganes_4k.fs`，SHA256 `33942E8DEFA65D8F1235BB0415281CD93C794D6501223E6989D27D4011CE94CB`。Gowin SRAM Program 完成，User Code `0x0000D0B9`，未写 Flash。

Mario 通过 USER1 加载，18434 个 32 位字全量回读匹配，RESUME 状态 `0x00`。用户确认实板运行正常。日志见 `build/jtag_read_ackfix_20261223/mario_load.log`。
