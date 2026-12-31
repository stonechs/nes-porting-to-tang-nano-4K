# V3.1.51 · USER1 配置写入优化

2026-12-31，基线 [V3.1.50](jtag_linear_v3.1.50.md)（`c28b186`）。[JTAG 桥](../NES/fpganes/src/NES4KJtagRomBridge.v)只改动 META 状态的一行写入选择逻辑。

IDLE 仍校验地址对齐和完整地址，只有配置字 `0x802000` 和有效字 `0x802004` 能进入 META。总线在应答前保持地址稳定，因而 META 只需判断 `wb_addr[2]`。该位为 0 时写入 Mapper 配置，为 1 时检查有效标记。若将来新增可写元数据地址，需重新核对这个前提。

USER1 保留 22 位字计数器，HyperRAM 端保留 22 位字节地址和 4 MiB 直通窗口。读回、ACK、CPU 换页及 Flash 格式均未改动。V3.1.50 的下载工具可继续使用。

## 资源和时序

使用 Gowin V1.9.11.03 Education 运行 `build.ps1`。对比两版 `build/<版本>/impl/gwsynthesis/NES4K_syn_resource.html` 的相同层次。

| 综合层次 | V3.1.50 LUT | V3.1.51 LUT | 增量 | 两版 REG |
| --- | ---: | ---: | ---: | ---: |
| 采样与命令处理 | 77 | 77 | 0 | 78 |
| RAM 控制 | 61 | 58 | −3 | 59 |
| ROM 桥 | 161 | 156 | −5 | 40 |
| 合计 | 299 | 291 | −8 | 177 |

整机数据来自 `impl/pnr/NES4K.rpt.txt`。综合器还重新映射了其他层次，整机减少的 38 Logic 不能全部计入 JTAG。

| 布线后资源 | V3.1.50 | V3.1.51 | 增量 |
| --- | ---: | ---: | ---: |
| Logic | 3,154 | 3,116 / 4,608 | −38 |
| LUT | 3,023 | 2,985 | −38 |
| ALU | 131 | 131 | 0 |
| Register | 1,793 | 1,793 | 0 |
| CLS | 2,017 | 2,022 / 2,304 | +5 |
| BSRAM | 10 | 10 / 10 | 0 |

`impl/pnr/NES4K_tr_content.html` 报告的同域 Fmax 为 HyperRAM 用户域 79.646 MHz、PPU 8.724 MHz、HDMI 像素域 57.819 MHz。全局 setup 违例端点从 371 增至 618，hold 仍为 0。TCK 未约束和部分时钟关系警告仍在。未修改约束，未完成全局时序签核。

## 回归和产物

- Icarus 6 项通过，覆盖 JTAG 透传、诊断关闭和开启、ROM 复位、22 位地址边界及 1 MHz TCK 串行访问。测试包含非法高位地址、未对齐地址、配置与有效标记读写以及连续 256 KiB 访问。两份旧测试台仍有端口位宽补零警告。
- Python 3.12 离线测试通过 39 项，包含 `tools/tests` 下 33 项和 `tests` 下 6 项。日志保存在 `build/V3.1.51/tester/`。
- `tools/flash/build_service.ps1` 重新汇编的 1 KiB 服务程序与 V3.1.50 的 SHA256 相同。
- 位流 `build/V3.1.51/impl/pnr/NES4K.fs` 的 SHA256 为 `6836525E2DF1DA51F02B18A0EF42A5BB24F53F1BC1F4493904B76663CA59DAAC`。本次未上板，未写 Flash。
