# V3.1.29 整机资源优化与验证

2026-12-24。基线为 V3.1.28（`2eb9634`），器件 GW1NSR-LV4CQN48PC6/I5，Gowin EDA V1.9.11.03 Education。目标是整机布局布线后的 Logic 至少降低 10%，即最多 2827。两次构建均为 **2803/4608，降低 10.79%**。保留 4K 版 NROM、CPU 字缓存、精灵 DMA、PPU、四通道 APU、640×480 HDMI 音视频、USER1 加载和虚拟手柄。DMC、UART 和运行时诊断沿用关闭配置。

## 整机与层级

| PNR 资源 | V3.1.28 | V3.1.29 | 变化 |
|---|---:|---:|---:|
| Logic | 3142 | 2803 | −339 |
| LUT | 2937 | 2619 | −318 |
| ALU | 205 | 184 | −21 |
| FF | 1573 | 1672 | +99 |
| 已用 CLS | 1979 | 1960 | −19 |
| 空闲 CLS | 325 | 344 | +19 |
| BSRAM | 10 | 10 | 0 |
| IOLOGIC | 27 | 27 | 0 |

Logic 占 60.83%，CLS 占 85.07%。四个通道要保留独立状态，时分复用增加了寄存器。实际空闲 CLS 只多出 19 个，后续扩展仍需关注布局和存储资源。数据来自两个工作树的 `build/final/NES4K.rpt.txt`。

| 综合层级（含子模块） | 原 LUT | 新 LUT | 原 ALU | 新 ALU | 原 FF | 新 FF |
|---|---:|---:|---:|---:|---:|---:|
| nes | 1890 | 1565 | 106 | 110 | 883 | 972 |
| nes.gen_apu.apu | 546 | 313 | 43 | 24 | 289 | 362 |
| nes.cpu | 461 | 370 | 39 | 47 | 114 | 98 |
| nes.cpu.micro2 | 64 | 7 | 0 | 0 | 19 | 3 |
| nes.shared.storage | 9 | 25 | 0 | 16 | 24 | 56 |
| nes.ppu | 625 | 639 | 24 | 23 | 407 | 407 |
| audio_bridge | 11 | 8 | 9 | 0 | 49 | 59 |
| sample_tx | 403 | 408 | 25 | 25 | 297 | 297 |
| memory | 244 | 254 | 15 | 0 | 95 | 96 |
| jtag_rom_loader | 131 | 128 | 0 | 0 | 131 | 130 |
| jtag_rom_bridge | 104 | 103 | 0 | 0 | 40 | 40 |

层级数来自 `NES4K_syn_rsc.xml`。父子层级有重叠，部分混音及译码成本转移到 `shared.storage`。综合器还会跨层级重排逻辑，未改源码的层级也有波动。整体收益以 PNR 为准。

## 工作时序

- [APU](../NES/fpganes/src/apu.v) 在原有 `clk_oam_tnd`（75/7 MHz）域使用四份通道状态和一套更新电路。CPU 使能时保存写数据、寄存器选择、旧使能位和帧事件。随后第 3、10、17、24 个 75 MHz 时钟依次处理 Pulse 1、Pulse 2、Triangle、Noise，其余两个时隙保持状态。两个 Pulse 保留不同的负向扫频修正。Triangle 采用按位取反的倒计数表示，Noise 采用二进制定时器，噪声波形仍由原 15 位移位序列生成。
- 每个通道在更新前取样。新混音值于下一个 CPU 使能沿同时更新，原实现于被取样状态产生后的第一个 PPU 沿更新。相同 PCM 序列延后 5 个 PPU 周期，约 0.933 µs。HDMI 仍以 48 kHz 取样，取样相位相对于波形有变化。状态位在各通道时隙更新，在 CPU 读采样时刻比较。该方案要求 4K 顶层的三点 CPU 分频和连续 PPU 时钟。
- [共用 SDPB](../NES/fpganes/src/nes.v) 的写端只写 128～159 的次级 OAM。每个 PPU 周期先读次级 OAM，另一读时隙依 CPU 相位 0、1、2 分别读取指令表（256～511）、Pulse 表（96～126）和 TND 表（0～75）。Pulse 中间值在相位 1 更新，相位 2 与 TND 相加。没有改变 OAM 的地址和采样沿。
- [CPU](../NES/fpganes/src/cpu.v) 的 `MyAddSub` 采用原生进位链。原译码中 B 表的第 18～9、7～5 和 2～0 位写入同一 SDPB，第 8、4、3 位保留原逻辑。IR 在取指后更新，首个执行状态对所有 256 个操作码均无写总线操作。查表结果在 CPU 相位 0 结束时锁存，先于相位 2 提交。修改 [MicroCode.v](../NES/fpganes/src/MicroCode.v) 时必须同步更新该表并运行译码对照。4K 顶层在四通道配置下同时启用 `NES_4K_AUDIO_SLOTS` 与 `NES_4K_DECODE_SLOT`，通用单元测试仍可走原并行实现。
- [HyperRAM](../NES/fpganes/src/NES4KCompactHyperRAM.v) 用 15 位 XNOR 序列产生两段各 16384 拍的等待，按事务类型直接比较 CK 与 CS 终止点。外部 CK、CR0、请求、ACK 及 32 位数据格式保持不变。[USER1](../NES/fpganes/src/NES4KJtagRomBridge.v) 按 15 位字地址覆盖整个 0x12020 字节窗口。普通模式中读回仅选择有效目标，错误地址由原状态机拒绝，错误响应的数据无效。[音频桥](../NES/fpganes/src/NES4KHdmiAudio.v) 用 3×5×5×7 的循环计数替代 525 分频加法器。

## 方案与复建

| 组合 | Logic | 选择依据 |
|---|---:|---|
| A | 未完成 | CHR 真双口方案在本器件报 RP0011，无 DPB，恢复原 CHR |
| B | 3101 | 尝试复用 PHY 返回字、进位链和启动计数。保留原 CPU 缓存 |
| C | 3094 | 混音表移入次级 OAM 空闲区，未复用通道 |
| D | 仅综合 | 共享通道替换原 sweep 实例，旧 SDC 定向报告报 TA2003，修正报告对象 |
| E | 2845 | 四通道时分、混音表、启动序列和 CPU 加法器 |
| F | 2904 | 重写 ALU 逻辑选择等，整机回升 |
| G | 2843 | 音频分频、发送选择和状态位移位组合 |
| H | 2837 | 加入 CPU 查表 |
| I | 2843 | 调整 Triangle 相位和 HyperRAM 发送选择 |
| J 与复建 | **2803** | 采用原数据发送选择，简化终止比较、USER1 地址及读回，独立更新通道状态位 |

候选是组合对照，不能将两行差额全部归因于单一改动。`build/J` 和 `build/final` 的位流逐行比较仅第 19 行生成时间不同。最终本地 `build/final/NES4K.fs` 的 SHA256 为 `B7F5DCCCF872740F96E6663C312C57456CA2246AEEB7560AC7D8D27DD34B96D5`。

## 验证范围

以下命令在实验工作树根目录运行。采用现有 Icarus、Gowin 原语库和 Verilator 脚本，运行本轮专项回归。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
$t = '.\NES_TangNano4K\NES\fpganes_4k\tests'
foreach ($name in 'cpu_stress','cpu_local_ppu','ppu_sprite_pipeline','ppu_oam_palette','simple2x_scaler','apu_slots','compact_hyperram') {
    powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_${name}_tb.ps1"
    if ($LASTEXITCODE) { throw $name }
}
powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_nrom_prg_start_tb.ps1" -SharedPPU
powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_hdmi_ecp5_tb.ps1" -CompareBaseline
powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_nes4k_hyperram_dma_integration_tb.ps1" -NoDmc
```

- [APU 与译码对照](../NES/fpganes_4k/tests/apu_slots_tb.sv) 通过 100000 个 CPU 使能、106 次半帧事件，比较四通道值、状态、IRQ、奇偶相位和对齐后的 PCM。循环遍历 256 个操作码，对照原组合译码并检查状态 1 的写使能。另在本地穷举 262144 种加减输入，结果、进位和溢出与 V3.1.28 一致。
- CPU 压力、工作 RAM 镜像、精灵流水线、OAM 与调色板、缩放、无 DMC 的 DMA 集成和共享模式下的 NROM 启动通过。共享 NROM 测试覆盖 0、7、30 拍三种响应延迟。HDMI 对照通过 840000 像素、399 个音频采样包与三路 TMDS。
- [加载地址](../NES/fpganes_4k/tests/loader_bounds_tb.sv) 遍历 18440 个字地址并拒绝越界和非对齐地址。单独按关闭诊断的配置验证桥读写。HyperRAM 原语模型通过 97 次读和 192 次写。全系统数字模型核对两段启动等待、71 个加载字、256 字节 DMA 和 71 次 CPU/DMA 外存访问，首次采样错过 0 次。四处常量调试输出的空敏感列表告警仍在。
- PNR 域内 Fmax 为 HyperRAM 用户 79.046 MHz、PPU 9.636 MHz、共享时隙 54.699 MHz、HDMI 像素 63.432 MHz。对应目标为 75、5.357、10.714、25.2 MHz。新增双向报告中 PPU 到共享时钟最差 setup/hold 为 +18.173/+54.358 ns，反向为 +11.252/+43.000 ns。没有新增时序例外。
- 全局仍有 251 个 setup、0 个 hold 违例端点。最差报告为 HyperRAM 返回字到 CHR 写数据端 −25.877 ns。150 MHz 串并转换域未给出 Fmax。全局时序尚未签核。未运行整个 test.ps1，未上板，未修改正式 dist。下一步用易失 SRAM 验证实际游戏、音频、手柄和长时间运行。

## 2026-12-24 实板验证

提交 ba2a44e 对应的 build/final/NES4K.fs 已写入 FPGA 易失 SRAM，Gowin 校验成功。使用项目原有 mario.NES，经 USER1 写入并逐字节回读匹配 73,736 字节，CPU 暂停已解除。日志位于 build/program_v3.1.29.log 和 build/mario_v3.1.29.log。未写 Flash。用户确认本次 Mario 实板测试成功。未分别记录画面、声音和操作的观察细节。
