# V3.1.33 整机 FF 优化

2026-12-24，实验分支 `exp/nes3133-ff`，基线为 V3.1.32（`36f6dfd`）。以 Gowin 布线后的整机 Logic Register as FF 为准，目标是节省 10%～15%，保留第 10 块 BSRAM。硬件为 GW1NSR-LV4CQN48PC6/I5，使用 Gowin V1.9.11.03 Education。4K 的时钟频率、CPU 微码、四路音频、HDMI、精灵数量、HyperRAM 和 USER1 地址范围不变。

## 资源

| 整机布线 | V3.1.32 | V3.1.33 | 变化 |
|---|---:|---:|---:|
| FF | 1681 | 1509 | −172（−10.23%） |
| Logic | 2881 | 2975 | +94（+3.26%） |
| LUT | 2697 | 2791 | +94 |
| ALU | 184 | 184 | 0 |
| CLS | 1971 | 1971 | 0 |
| BSRAM | 9/10 | 9/10 | 0 |

| 综合层级，含子层 | 原 FF | 新 FF | 原 LUT | 新 LUT |
|---|---:|---:|---:|---:|
| 四通道 APU | 362 | 221 | 309 | 233 |
| 次级 OAM、混音与译码共享 RAM | 56 | 57 | 25 | 169 |
| USER1/2 加载器 | 131 | 99 | 131 | 202 |
| JTAG ROM 桥 | 40 | 40 | 104 | 35 |
| CPU | 117 | 117 | 477 | 507 |
| PPU | 407 | 407 | 640 | 633 |
| 整机综合 | 1675 | 1503 | 2695 | 2788 |

综合与布线的 FF 总数均减少 172。APU 加共享 RAM 合计减少 140 FF、增加 68 LUT。加载器和 ROM 桥合计减少 32 FF、增加 2 LUT，部分选择逻辑跨层重新映射。CPU RTL 未改，综合映射仍有波动。本轮为后续寄存器密集型逻辑留出空间，空闲 CLS 仍为 333。

## 状态存储和时隙

[ApuSlots](../NES/fpganes/src/apu.v) 每通道 65 位。高 32 位包含控制、扫频、长度、重启标志、包络及包络分频的高三位，移入 [OamTndRam](../NES/fpganes/src/nes.v) 的现有 SDPB。低 33 位继续在四个时隙轮转。三角波没有扫频器，借用该通道扫频字段中的七位保存线性计数。直接用锁存的写数据查长度表，去掉原来有效的七位长度预存。增加一位初始化标志。合计 −128 −7 −7 +1 = −141 FF。

共享端口从 16 位扩至 32 位，原初始化常量和物理比特偏移不变。原 16 位字地址右移一位，用原地址最低位选择半字。增加一位半字选择寄存器。次级 OAM 写只打开对应的两个字节使能。

| 32 位行号 | 内容 |
|---|---|
| 0～37 | Triangle + Noise 混音表 |
| 48～63 | Pulse 混音表 |
| 64～79 | 次级 OAM 的 32 项，每项占半字 |
| 128～255 | 256 个操作码的 B 表，每项占半字 |
| 256～259 | Pulse 1、Pulse 2、Triangle、Noise 的状态高位 |
| 260～263 | 保留为全零，复位后的第一轮只读 |

以 PPU 上升沿为第 0 拍，一点共 14 个 75 MHz 用户时钟。[NESClockGen](../NES/fpganes/src/NESClockGen.v) 在分频计数 6 或 2 时使能 SDPB。读写同时发生时，两个端口必定访问不同区域。

| 拍 | 写端口 A | 读端口 B | 当拍消费的上一笔读结果 |
|---:|---|---|---|
| 0 | 按需写次级 OAM | 读 APU | 译码或混音 |
| 3 | 按需写 APU | 读次级 OAM | 更新通道 |
| 7 | 不写 | 读 APU | 保存次级 OAM 输出 |
| 10 | 按需写 APU | 读译码或混音 | 更新通道 |

CPU 每三点提供六个通道时隙，前四个依次更新四个通道，末两个不写 APU。复位时清初始化标志，首轮从零行读数据，同时写入正式行，完成 Noise 后才读取正式行。这样在 ROM 重载时无需清空整块 RAM。

## USER1

[同步加载器](../NES/fpganes/src/jtag_loader/jtag_user1_word_loader_sync_ip.v) 在有效读 ACK 时直接将返回字装进 33 位扫描寄存器，高位置零。忙时拒绝新扫描，写事务仍保持原地址和数据直到 ACK。读地址递增时机、连续读和最后一字的 READ_DATA_END 保持。仅在成功读后的下一次有效扫描使用返回值。非读命令伴随的 TDO 内容不再保证重复上一个读字，主机应忽略它。USER2、回环模式和 16 位字地址宽度保留。

## 时序

[SDC](../NES/fpganes_4k/src/NES4K_V1_0_120.sdc) 仅对该 SDPB 的数据、地址、特定选择信号及其输出到 APU 和 PPU 的路径声明 3 拍 setup、2 拍 hold。相邻有效边沿最少相隔 3 拍。下降沿产生的 oam_slot 在 0.5 和 7.5 拍切换，到下一次查表最短 2.5 拍。分频计数器到 CEA、CEB 仍按单周期检查。若改变时隙、输入来源或时钟分频，需重新验证这些条件。

| 布线后检查 | 结果 |
|---|---:|
| 75 MHz 用户域 Fmax | 79.923 MHz |
| PPU 域 Fmax | 10.109 MHz |
| 共享音频时隙域 Fmax | 48.887 MHz |
| HDMI 像素域 Fmax | 58.420 MHz |
| ADA / ADB 最差 setup 余量 | +31.177 / +26.487 ns |
| DI / DO 最差 setup 余量 | +14.498 / +14.462 ns |
| CEA / CEB 最差 setup 余量 | +1.747 / +8.737 ns |
| 上述端口最小 hold 余量 | +0.969 ns |
| 整机 setup / hold 违例端点 | 390 / 0 |

所有列出的同域频率达到目标。全局 STA 未签核，仍有 TCK 未约束和时钟关系警告。直接按单周期分析的早期共享方案，75 MHz 域报告为 44.137 MHz。最终数字包含按实际有效边沿设置的多周期约束及重新布局布线，不能理解为组合逻辑提速。

## 对照与复现

单独增加一块 32 位 SDPB 的方案测得 1508 FF、2908 Logic，占用 10 块 BSRAM，按要求放弃。CPU 压缩索引方案为 105 FF、531 LUT，拆分译码方案为 101 FF、492 LUT。两者均未纳入本版。

在 NES_TangNano4K 下使用以下 PowerShell 命令。测试工具为 Icarus、Gowin 原语模型、Verilator 和 Visual Studio C++ Build Tools 等。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1
$tests = 'NES/fpganes_4k/tests'
foreach ($name in 'apu_slots','compact_hyperram','chr_write_window','jtag_busy_guard','nes4k_virtual_controller','user2_scan','ppu_sprite_pipeline') {
    powershell -NoProfile -ExecutionPolicy Bypass -File "$tests/run_${name}_tb.ps1"
    if ($LASTEXITCODE) { throw $name }
}
powershell -NoProfile -ExecutionPolicy Bypass -File "$tests/run_nrom_prg_start_tb.ps1" -SharedPPU
powershell -NoProfile -ExecutionPolicy Bypass -File "$tests/run_ppu_sprite_pipeline_tb.ps1" -SharedAPU
```

### 验证范围

- APU 运行 100000 个 CPU 使能拍，覆盖 106 个半帧事件。四通道采样、混音 PCM、状态和 IRQ 与独立并行实现一致。第 32768 拍后插入软复位。附带检查全部 32 个次级 OAM 地址、无同址读写、256 个操作码的共享译码。九项专项均通过，未跑全量 test.ps1。
- NROM 启动等待 0、7、30 拍通过。整机 HyperRAM 仿真写入 71 个 PRG 字，DMA 传输 256 字节，71 次请求完成，未观察到错过下一拍。PHY 测试覆盖 97 次读、192 次写和 3 次 CR0 写。
- USER1 在 1 MHz TCK 下通过 CHR、PRG、META 的 TDO 比对，包括续读与最后一个字。忙时保护、虚拟手柄、USER2 的 128 种状态、加载器地址范围与音频采样 LFSR 通过。
- 精灵流水线在原配置和共享配置均通过。共享测试在每个 APU 时隙写入，检查八个精灵的坐标、图案和第九个精灵的溢出标志。

本地最终报告及位流留在 `build/soc4`，测试日志位于 `build/test`。位流 SHA256 为 `F4E9CEED74E126564EDB6131F8DFEF19B2383A658EDDEF8C00CBCC0DCF9A297C`。未进行板级下载、游戏实测或发布。
