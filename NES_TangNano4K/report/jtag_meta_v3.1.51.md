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
- 位流 `build/V3.1.51/impl/pnr/NES4K.fs` 的 SHA256 为 `6836525E2DF1DA51F02B18A0EF42A5BB24F53F1BC1F4493904B76663CA59DAAC`。

## 2026-12-31 · 外置 Flash 实板启动

使用提交 `9b65a80` 的上述位流。Gowin Programmer 以 2.5 MHz 对 GW1NSR-4C 执行 SRAM Program and Verify，校验成功，User Code 为 `0x00006E1B`。未写 FPGA 配置 Flash。使用源码版 `nes_flash.py` 的 Board 接口，USER1 标称 1 MHz，外置游戏 Flash 的 JEDEC ID 为 `856016`。

写入前检查每个目标槽的 11 个扇区为空，写入时逐块校验，续槽完成后再发布首槽。从 Flash 选槽启动时保持游戏 CPU 暂停，经 USER1 比对全部 PRG、初始 CHR、配置及有效字，再释放 CPU。下表计数单位为 32 位字，32 KiB PRG 的镜像也参与比对。

| 槽位 | 菜单文件名 | Mapper / PRG | 启动回读一致 | HDMI 采集与 Start 测试 |
| --- | --- | --- | ---: | --- |
| 12 | Mines.nes | MMC1 / 32 KiB | 18,434 | 进入扫雷棋盘 |
| 13～16 | Contra.nes | UxROM / 128 KiB | 34,818 | 显示标题并进入第一关 |
| 17～24 | chess.nes | MMC1 / 256 KiB | 67,586 | 进入国际象棋棋盘 |

三款均使用 CHR RAM。原 1～11 号槽和默认 1 号保留。完成后重新扫描，菜单共 14 款，跨页选择可见 12、13、17 三个新首槽。只验证启动和基本输入，未覆盖长时间运行、所有关卡或存档。安装前另一次 JTAG 临时直载魂斗罗时，数据比对通过但画面呈红色。Flash 启动成功，直载异常原因未确定。采集图和日志仅保存在本地 `build/V3.1.51/board_mapper/`。

## 2026-12-31 · 魂斗罗直载复测

沿用板上位流，未重新配置 SRAM，未改写 Flash。用同一份 `Contra.nes` 分别从菜单、正在运行的魂斗罗和挖地雷切换到 JTAG 直载。三次均回读 34,818 个字一致，按 Start 后均到达第一关提示画面。第三次继续采集到丛林关卡的角色和背景，状态为 `flags=0000C302 slot=0 valid=True`。三次未复现红屏，尚未确定前一次异常原因。日志见本地 `build/V3.1.51/board_mapper/retest_direct.log`。
