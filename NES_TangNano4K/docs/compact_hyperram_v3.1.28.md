# V3.1.28 · 4K NES 单字 HyperRAM 控制器

2026-12-24，在 `exp/nes328-area` 从 V3.1.27（`5f14ebf`）开始，目标为整机布线后 Logic 降低至少 10%，即不超过 3410。使用 Gowin EDA V1.9.11.03 Education（81398），器件 GW1NSR-LV4CQN48PC6/I5。两次构建均得到 **3142/4608**，减少 **647（17.08%）**。本实验版本已完成首轮无头板测，未合入发布线。

## 资源从哪里省下来

| 布线后整机 | V3.1.27 | V3.1.28 | 差值 |
|---|---:|---:|---:|
| Logic | 3789 | 3142 | −647 |
| LUT | 3564 | 2937 | −627 |
| ALU | 225 | 205 | −20 |
| 寄存器 | 2259 | 1573 | −686 |
| 占用 CLS | 2162 | 1979 | −183 |
| 空闲 CLS | 142 | 325 | +183 |
| IOLOGIC | 26 | 27 | +1 |
| BSRAM | 10 | 10 | 0 |

Logic 约占芯片 68.2%。占用 CLS 降低 8.46%，仍占 85.9%。BSRAM 仍为 2 SP、7 SDPB、1 pROMX9。两版的 13 个 HyperRAM 引脚位置、I/O 标准与上下拉设置逐项一致。整机数据取自各自的 `build/final/NES4K.rpt.txt`。

| 综合层级，含下级 | LUT | ALU | FF |
|---|---:|---:|---:|
| 原 memory.gowin_bridge，含 IP 和桥 | 837 | 30 | 778 |
| 新 memory.compact_bridge，含控制和收发 | 152 | 15 | 92 |

层级来源为 `NES4K_syn_rsc.xml`。这两个计数包含各自的 PHY，不能把 685 LUT 的差额归给原适配层，也不能直接当成整机布线的节省量。新设计使用 12 个 OSER4 与 9 个 IDES4。CPU、PRG 字缓存、精灵 DMA、PPU、四通道 APU、HDMI 音频、JTAG 装载和虚拟手柄的实现保持不变。DMC 和 UART 沿用关闭配置。

## 设计与取舍

1. [原配置](../NES/fpganes/src/hyperram_memory_interface/hyperram_memory_interface.ipc) 为 x8、150 MHz、初始延迟 6、Burst16。NROM 每次只需要对齐的 32 位字。原桥需要选择四个字中的一个，写入时屏蔽其他字并排空突发。
2. [新控制器](../NES/fpganes/src/NES4KCompactHyperRAM.v) 直接生成 CA、CS#、差分 CK、DQ 和 RWDS。每笔写只发送目标字的 4 字节，支持独立字节屏蔽。读只保留最先收到的一个字，随后结束物理传输。保留主机的 REQ/ACK 电平握手，直到看到请求撤回才释放 ACK。写 ACK 只表明发送结束，存储结果要靠回读确认。
3. PLL 保持 150 MHz，CLKDIV 二分频提供 75 MHz 用户时钟，外部 CK 在传输时为 75 MHz。PPU 为 75/14 MHz，CPU 为 75/42 MHz，HDMI 像素时钟 25.2 MHz。去掉原厂自动训练，改为每个 CK 采四个点，根据 RWDS 上升沿选择其后的 DQ 样点。若未连续识别两个半字，保持请求待处理并重试。持续无响应时没有超时退出。
4. 复位低电平和恢复等待各 16384 个用户周期，约各 218.45 µs。写 CR0 = `0x8F0F`，读回比较位 7 至 3。匹配后才放行，失败则重试。数字模型按初始延迟 5、固定双倍、从首个 CA 边沿计第 12 个 CK（编号从 0 开始）写首字节。编码参考 [HyperBus 规范表 5.3](https://www.mouser.com/pdfdocs/cypress_hyperbus_specification.pdf#page=19)。原工程标注的型号为 W956x8MKY，尚未用该型号的专用模型或实板验证这套假设。CR0 可读回也不能证明阵列写入窗口正确。
5. [顶层](../NES/fpganes/src/NES_TN4K.v) 在当前 Gowin 工程的共享编译单元中定义 `NES_4K_COMPACT_PHY`。预定义 `NES_4K_VENDOR_PHY` 可选择原路径。单独编译 [内存模块](../NES/fpganes/src/NES4KMemoryController.v) 时，未定义新宏即选择原路径。原厂 IP 文件保留。本次没有重建带回退宏的整机。

## 试验与时序

| 方案 | Logic | FF | 占用 CLS | 全局 setup / hold 端点 |
|---|---:|---:|---:|---:|
| 基线 | 3789 | 2259 | 2162 | 799 / 0 |
| A 假定延迟 7，不设置 CR0 | 3094 | 1570 | 1984 | 325 / 0 |
| B 写 CR0，未回读 | 3166 | 1571 | 1998 | 329 / 1 |
| C 写 CR0，检查延迟和固定模式 | 3142 | 1573 | 1979 | 325 / 0 |

A 依赖器件复位默认配置。B 本次布线的 ACK 到 JTAG 桥首级同步寄存器 hold 为 −0.172 ns。选择 C，可以阻止在未确认配置时访问 PRG，同时比 A 多留 5 个 CLS。以上是各次布局结果，无法据此推断增加比较器必然节省资源。

| 域内 Fmax（MHz） | 目标 | 基线 | C 及复建 |
|---|---:|---:|---:|
| HyperRAM 用户 | 75 | 77.083 | 91.222 |
| PPU | 5.357 | 9.932 | 10.577 |
| HDMI 像素 | 25.2 | 53.695 | 56.056 |

SDC 仅更新注释，未增加例外。STA 未给出 150 MHz 串并转换参考域的 Fmax，用户域 Fmax 无法证明引脚采样裕量。仍有 TCK 未约束、时钟关系警告和全局 setup 违例，未完成时序签核。

## 复现与验证

在工作树根目录执行以下命令。

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
$t = '.\NES_TangNano4K\NES\fpganes_4k\tests'
powershell -ExecutionPolicy Bypass -File "$t\run_compact_hyperram_tb.ps1"
```

新增脚本使用 Icarus Verilog 14.0 和本机 Gowin gw1n 的 `prim_sim.v`。可以用 `-ToolRoot` 和 `-PrimLib` 指定安装位置。Icarus 要求先声明后引用，脚本仅在 `impl/sim/compact` 内提前声明部分信号，保留原驱动和表达式。综合直接使用仓库 RTL。四处常量调试输出有空敏感列表警告，测试不读取这些输出。

- [引脚测试](../NES/fpganes_4k/tests/compact_hyperram_tb.sv) 使用真实原语仿真库和[数字存储模型](../NES/fpganes_4k/tests/hyperbus_fixture.sv)。完成 192 笔写和 97 笔正常读检查，覆盖 16 种字节掩码、错误 CR0 回读、缺失或不完整的 RWDS、重试和事务中复位。12 组离散延迟从 1.3 到 6.8 ns，交替叠加 ±0.1 ns 偏斜。正常读请求到 ACK 为 23 个用户周期，约 307 ns。首次 CPU 采样在第 28 拍，模型内相差 5 拍，约 67 ns。此数字不包含真实芯片与 PCB 延迟。
- [集成测试](../NES/fpganes_4k/tests/compact_nes_tb.sv) 从 USER1 主机的总线侧写入并回读 71 个 PRG 字，写入 mapper 配置和有效标记。实际 CPU 从复位向量取指，执行合成测试程序，向 $4014 写入 $81。逐字节核对 256 次 $2004 写入及 CPU 本地 RAM 结果。CPU 和 DMA 共完成 71 次外存访问，首次采样错过 0 次。未仿真物理 TCK 和 HDMI 接收端。
- 既有 21 组回归全部通过。按 `run_<名称>_tb.ps1` 分别运行 ppu_unit_core、sprite_dma、nes4k_hyperram_dma_integration、hyperram_oam_dma、ppu_sprite_pipeline、ppu_top_sprite、ppu_oam_palette、ppu_sprite_frame_count、ppu_sprite_window_probe、ppu_sprite0_reanchor、ppu_overflow_reanchor、apu_rom、hdmi_ecp5、simple2x_scaler、frame_reanchor_end_to_end、gowin_hyperram_word、nrom_loader_word。另跑两组 DMA 的 `-NoDmc`、nrom_prg_start 的 `-SharedPPU`、hdmi_ecp5 的 `-CompareBaseline`。其中单独编译旧内存路径的测试只证明兼容性，新控制器由上述两项专测覆盖。日志保留在本地 `build/regression/`。

## 构建留档与下一步

两次完整构建得到相同资源、时序和配置数据。784 行位流仅第 19 行时间注释不同。以下均为本地 SHA256。

| 文件 | SHA256 |
|---|---|
| 基线 ../nes327-area/build/final/NES4K.fs | `f98d9f47fb6f90c22e574fe4abfb9f69046dadbab221c235846d3794613051c4` |
| build/C/NES4K.fs | `516905e0a0bf7ad7dbd0f20356758a5ab16e53669246edde38d46d7c7af350d8` |
| build/final/NES4K.fs 及 NES_TangNano4K/NES/fpganes_4k/impl/pnr/NES4K.fs | `4b5b650d7b6137071fd9798c4d781c7d883e2e17f935c51a34f768c81c73fdae` |

## 2026-12-24 · V3.1.28 无头实板验证

在提交 `f83a1f8` 上使用上表的复建位流，板卡为 FT2CH 通道 0 的 GW1NSR-4C（ID `0x0100981B`）。Gowin Programmer 2.5 MHz、操作 4 完成一次 SRAM Program and Verify，报告 Verify success。User Code `0x0000DF79` 与位流头一致，Status Code `0x0003B020`。全程未写 Flash。

1. USER1 标称 TCK 1 MHz，先 HOLD。生成 64 KiB 随机数据，SHA256 为 `287c309961e72dea6c342f234c3be9887cce38e9434fed940a5edf8a96fbddf0`。先验证前 8 字，再从地址 0 起依次写入全量按位反码和原数据，每轮逐字读取比较，验证范围 0x0000 至 0xFFFF。两轮各 16,384 个 32 位字，均 0 错误。每轮写后 USER2 为 `0x30`，读后为 `0x10`，期间 CPU 保持暂停。
2. 使用 `dist/V3.1.20/load_rom_user1.py` 直接加载此前的 `pig.NES`（24,592 字节，SHA256 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`）。全量载荷 18,434 字，73,736 字节逐字节一致，用时 4.580 秒。HOLD、WRITE、READBACK、RESUME 对应 USER2 为 `0x10`、`0x30`、`0x10`、`0x00`。后续再读三次均为 `0x00`。
3. 本次验证了该板在当前条件下的初始化、JTAG 读写及解除暂停。USER2 只能显示加载器状态，无法证明 CPU 在持续执行。未做断电冷启或温度、电压、采样相位扫描，未观察游戏画面、音频或手柄。

本地记录在 `build/` 下的 `scan_v3.1.28.log`、`program_v3.1.28.log`、`probe328.py`、`probe328.log`、`pig_v3.1.28.log` 和 `run_v3.1.28.log`。

## Mario 实板补充

使用项目原有 mario.NES 加载，18,434 字全量回读一致，USER2 恢复为 0x00。用户确认游戏运行成功。音频和手柄未单独确认。日志为本地 build/mario_v3.1.28.log。
