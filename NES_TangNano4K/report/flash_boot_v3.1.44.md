# V3.1.44 · 6502 独占 SPI Flash 后的资源与验证

2026-12-30，Tang Nano 4K，基线为 [V3.1.43](flash_boot_v3.1.43.md)（`0251025`）。使用 Gowin EDA V1.9.11.03 Education，目标 GW1NSR-LV4CQN48PC6/I5。两版均保留完整 NES、HDMI 四路游戏音频、HyperRAM、JTAG 直载、虚拟手柄和片内启动 ROM。

**整机布线后节省 64 Logic（2.09%）和 40 FF（2.22%）。** 其中 SPI 端口本身只需 21 LUT、15 FF。默认启动、选槽和烧录共用同一份位流。见[构建、操作与兼容说明](../docs/flash_boot.md)。

## 去掉了哪些硬件

- [SPI 外设](../NES/fpganes/src/NES4KFlashBoot.v)只接受 6502 的字节读写。移除原 USER1 `0x12020`、`0x12024` 的译码、应答和 32 位回读选择。JTAG 无法直接发 SPI 命令或驱动引脚。
- [选槽工具](../tools/flash/nes_flash.py)通过普通 PRG 通道写入 16 字节复位程序。6502 将槽号放入零页 `$02`，再启动[片内程序](../tools/flash/boot.s)。冷启动忽略零页残值。槽号 0 表示重读默认目录。
- [烧录服务](../tools/flash/service.s)使用 `$2006/$2007` 把 4 字节回复写到 CHR 开头，写完后清除卡带有效字。主机只轮询元数据，等服务结束并暂停 CPU 后才读取 CHR。游戏载入时会覆盖回复。省掉 24 位回复、8 位结果、6 位选槽、失败和选槽状态各 1 位，共 40 FF。
- [ROM 桥](../NES/fpganes/src/NES4KJtagRomBridge.v)保留通用卡带元数据端口。CPU 和 USER1 仍共享 PRG、CHR、配置和有效字。为防止冲突，[顶层](../NES/fpganes/src/NES_TN4K.v)在启动程序搬运期间只允许主机读元数据。加载中、服务模式和实际槽号复用原配置字。SPI 协议和 JTAG 协议已分开，存储访问仍需仲裁。

## 整机布局布线

数据来自两版 `build/<版本>/impl/pnr/NES4K.rpt.txt`。

| 资源 | V3.1.43 | V3.1.44 | 变化 |
| --- | ---: | ---: | ---: |
| Logic | 3,062 | 2,998 | −64 |
| LUT | 2,951 | 2,887 | −64 |
| ALU | 111 | 111 | 0 |
| FF | 1,798 | 1,758 | −40 |
| CLS | 2,034 | 2,021 | −13 |
| BSRAM | 10 | 10 | 0 |

启动 ROM 的代码从 218 B 增至 228 B，加上 6 B 向量共 234 B，仍在同一块 2 KiB BSRAM 内。整机剩余 1,610 Logic，BSRAM 已用完。

## 综合层次分布

数据来自 `NES4K_syn_rsc.xml`。小计和整机行包含前面的模块，不能重复相加。

| 综合层次 | 旧 LUT | 新 LUT | Δ LUT | 旧 FF | 新 FF |
| --- | ---: | ---: | ---: | ---: | ---: |
| flash_boot（含 SPI、启动控制与 ROM） | 165 | 36 | −129 | 57 | 17 |
| jtag_rom_bridge | 46 | 144 | +98 | 40 | 40 |
| 上述两块小计 | 211 | 180 | −31 | 97 | 57 |
| jtag_rom_loader | 133 | 133 | 0 | 131 | 131 |
| nes | 1,741 | 1,704 | −37 | 1,060 | 1,060 |
| memory | 276 | 274 | −2 | 96 | 96 |
| 整机综合 | 2,953 | 2,888 | −65 | 1,792 | 1,752 |

原来 ROM 桥读回后还要经过 Flash 模块的选择器。去掉这一级后，综合工具重新合并和归属了读回逻辑，桥还承担通用配置字写入。因此仅看 Flash 层次会高估整机收益。两块合计少 31 LUT，其他层次合计少 34 LUT。布线后的实际节省以整机 Logic 为准。

新的 36 LUT 分为 SPI 移位器 19 LUT、14 FF，片选 2 LUT、1 FF，启动控制和 CPU 读回 15 LUT、2 FF。启动控制的两个 FF 保存加载状态和 PRG 半区。

## 验证

在 `NES_TangNano4K` 下运行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1` 完成综合、布局布线和位流生成。用 `tools/flash/build_boot.ps1 -Update` 同步启动程序，用 `tools/flash/build_service.ps1` 生成 1 KiB 服务镜像。

| 测试 | 实测结果 |
| --- | --- |
| `tests/run_flash_tb.ps1` | 两项 Verilator 仿真通过。6502 读 ID、擦除、判空、页写、校验、故意比对失败及经 PPU 写 CHR 回复通过 |
| 驻留启动程序 | 默认启动 10,386,854 个 PPU 周期，写入 65,536 B PRG 和 8,192 B CHR。覆盖槽 63、镜像、旧槽、非法标志、空目录、拒绝旧专用地址及 JTAG 回退 |
| JTAG 与 NROM | `run_nes4k_jtag_prg_word_tb.ps1`、`run_nes4k_jtag_rom_reset_tb.ps1`、`run_jtag_passthrough_tb.ps1`、`run_nrom_prg_start_tb.ps1` 通过。NROM 覆盖等待 0、7、30 拍 |
| Python | 加载器与 Flash 工具 16 项，虚拟手柄 5 项，全部通过 |

旧复位测试首次失败。它用 ROM 桥复位模拟用户暂停，还假设首次写 PRG 就会清除有效字。V3.1.43 的桥复位已经会清除有效字，PRG 写入也不会自动清除。修订后的[测试](../tests/nes4k_jtag_rom_reset_tb.sv)接入 NESClockGen，分别检查 HOLD 保留配置、工具显式清除有效字再替换 PRG、PLL 失锁复位清除有效字。该修订只改测试与其运行脚本。

### 实板

1. SRAM Program and Verify 成功。默认 Mario 的配置为 `00014100`，有效字正确。Mario、Pig、Balloon 每槽均核对 18,434 个 32 位字，预期配置包含实际槽号。
2. CHR 读到 `85601680`，即 JEDEC ID `85 60 16` 和成功码 `80`。槽 1 的旧镜像校验通过，跳过历史 CRC 所在的 4 字节。对同一槽发送故意错误的只读比对数据，返回 `850000E2`，低字节为预期的 `E2`。
3. V3.1.40 原版 USER1 脚本直载 Pig，完整回读通过。随后执行 `select(0, resume=False)`，约 2.10 秒后回到默认 Mario。该次计时包含选槽程序注入和 HOLD，不含随后整槽回读。核对后恢复运行，USER2 为 `00`。

以上首轮实板验证只写入 FPGA 易失 SRAM 和运行内存。以下为追加的擦写及视听测试。

### 2026-12-30 追加实板验证

在提交 `a924660` 上核对下表位流、服务程序的 SHA-256 后，使用 Gowin Programmer 以 2.5 MHz 再次写入并校验易失 SRAM。自动启动默认槽 1，未发选槽命令就读回了 Mario 的全部 18,434 个字，和带槽号的预期值一致。全程未写 FPGA 配置 Flash。

- **视听与手柄。** 分别从槽 1～3 载入游戏，各核对 18,434 个字，释放 CPU 后通过 USER1 模拟 Start 按下及松开。USB3 Video 以 640×480 采集，每款约 8.65 秒。USB3 Digital Audio 以 48 kHz 双声道采样，仅统计电平。Mario 从标题进入 1-1，Pig 进入追逐场景，Balloon 进入气球对战。三款画面都在变化。Mario 与 Balloon 的标题画面接近静音，游戏开始后均有持续音频，Pig 在标题和游戏中均有音频。采样峰值触及 16 位满量程，未做主观听音或失真判定。
- **外置 Flash。** 读到 JEDEC ID `85 60 16`。测试仅使用槽 63 的首个扇区 `0x3F0000–0x3F0FFF`。先执行 BLANK 和全 FF 的 VERIFY 确认空白，再由 6502 写入 16 页各 256 字节测试数据。写后自校验和单独的 VERIFY 均通过。再次判空如期返回 `850000E2`。重新核对 ID 后擦除该扇区，BLANK 和全 FF 的 VERIFY 再次通过，4,096 字节均已恢复为 FF。
- **擦除后复查。** 原版 USER1 直载 Pig 并全量校验通过。再分别选择 2、3、0，三个槽的 PRG、CHR 和卡带元数据均再次完整匹配。选槽耗时分别为 2.094、2.094、2.047 秒，不含整槽回读。最后恢复默认 Mario，配置字 `00014100`，有效字正确，USER2 为 `00`。未写槽 1～3 和默认目录，未做断电重启。

本地日志和采集截图位于 `build/V3.1.44/board_20261230_212258/`，未纳入 Git。

### 时序

`NES4K.tr.html` 的全局统计从 592 个 setup 违例端点降至 333 个，hold 为 0，尚未完成时序签核。各域 Fmax 不能代替全局路径检查。

| 时钟 | 目标 MHz | 布线后 Fmax MHz |
| --- | ---: | ---: |
| HDMI 像素 | 25.200 | 59.724 |
| HyperRAM 用户 | 75.000 | 75.907 |
| PPU | 5.357 | 10.392 |
| CPU RAM | 5.357 | 33.006 |
| OAM/TND | 10.714 | 50.073 |
| TAP | 20.000 | 293.771 |

### 本次产物 SHA-256

相对于 `build/V3.1.44/`，仅记录本地验证文件。

| 文件 | SHA-256 |
| --- | --- |
| `impl/pnr/NES4K.fs` | `81C95AB283CBBEAF1A1572A9C59DC0F3008722B9C934D79A4D710CC9F91A710B` |
| `boot.bin` | `525F85A5551C5676CC49C07C119B01D6A83FA302C3F9CBA15486C8791EC2F5A6` |
| `service.bin` | `43252B146318D63D41C7137285E7C40B68FFFBAC4530139AA3522ADE7781436F` |
