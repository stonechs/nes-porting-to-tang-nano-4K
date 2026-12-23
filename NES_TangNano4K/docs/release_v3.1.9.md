# V3.1.9 正式版本

2026-12-23。基于 V3.1.8 精简 JTAG ROM 桥。

- 移除桥内 32 位读回寄存器，PRG、CHR 和 META 采用组合读回路由。请求和 ACK 由状态与同步信号产生。
- JTAG ROM 桥寄存器由 74 降至 40，LUT 由 123 降至 106。整机 Logic 为 4183/4608，FF 为 2551，BSRAM 为 10/10。
- Gowin 综合、布局布线和位流生成成功。HyperRAM 参考时钟 Fmax 为 79.302 MHz，system 为 54.037 MHz。全局仍有 729 个 setup、1 个 hold 违例端点，时序尚未签核。
- 最终 RTL 全量仿真、META 和 HyperRAM 端到端专项通过。Mario 已写入并全量回读匹配，用户确认实板运行正常。位流仅写入 SRAM，未写 Flash。

独立旧测试的限制和测试位流 SHA256 见 [JTAG 读回透传记录](jtag_read_passthrough_v3.1.9.md)。本次未创建新的发布包。
