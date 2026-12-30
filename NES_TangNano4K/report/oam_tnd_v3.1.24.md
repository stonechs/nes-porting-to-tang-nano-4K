# V3.1.24 · 二级 OAM 与 APU 混音表共用一块 BSRAM

2026-12-24，基于主线 V3.1.23 的 `83ecbb3`。实验分支 `exp/nes324-area`，工作树 `D:\2026work\experiments\nes324-area`。目标器件 GW1NSR-LV4CQN48PC6/I5，使用 Gowin EDA V1.9.11.03 Education。整机保留 CPU、PPU、四通道 APU、HDMI 音频、JTAG 下载和虚拟手柄、Gowin HyperRAM 与 PRG 字缓存。DMC 沿用关闭配置。

## 设计和地址分配

V3.1.23 的二级 OAM 只用 32 字节，已独占一块 SDPB。原来的音频表中，Triangle 与 Noise 组成的索引为 `3 × Triangle + 2 × Noise`，范围 0–75。两者合用 [OamTndRam](../NES/fpganes/src/nes.v)，写口 A 和读口 B 均配置为 16 位。只读表在配置 FPGA 时初始化。

| 字地址 | 内容 | 访问 |
|---|---|---|
| 0–75 | 76 个 16 位 TND 曲线值 | B 口只读 |
| 76–127 | 隔离区 | 无有效混音索引 |
| 128–159 | 8 个精灵 × 4 字节，低 8 位有效 | A 口写入、B 口读出 |
| 160–1023 | 未使用 | 无访问 |

写地址固定为 `128 + sprtemp_ptr`。两路 Pulse 仍独立查表，和 TND 结果同拍相加，保留 16 位精度。主 OAM 仍有独立写口，CPU 向 $2004 写入与评估器写二级 OAM 可以同时进行。4K 顶层只在启用 APU 并关闭 DMC 时选择共享路径。独立模块默认保留本地存储实现，供其他配置和对照测试使用。

## 一个像素周期内的事件

[NESClockGen](../NES/fpganes/src/NESClockGen.v) 使用同一个 75 MHz 计数器生成 5.357143 MHz 的 PPU 时钟及 10.714286 MHz 的读时钟。读时钟由寄存器输出。选择信号在 75 MHz 下降沿跟随 PPU 电平，避开读时钟上升沿。

| 从 PPU 上升沿算起的 75 MHz 周期 | 动作 |
|---:|---|
| 0 | 根据上一拍的地址和写使能写入二级 OAM，启动本拍地址生成 |
| 4 | B 口采样本拍二级 OAM 地址 |
| 7 | PPU 下降沿锁存 OAM 字节 |
| 11 | B 口采样 TND 索引 |
| 14 | PPU 上升沿使用 OAM 字节，同时锁存 TND 与 Pulse 查表结果 |

每次读出到锁存有 3 个用户周期，约 40 ns。未增加 CPU、PPU 或混音器的整拍延迟。时钟和读地址在 [SDC](../NES/fpganes_4k/src/NES4K_V1_0_120.sdc) 中单独检查，无新增 false path 或多周期例外。

## 方案和构建记录

| 方案 | 布线 Logic | FF | 空闲 CLS | 取舍 |
|---|---:|---:|---:|---|
| V3.1.23 | 4211 | 2437 | 38 | 上一轮已上板 |
| A 调色板 RAM16S1 | — | — | — | 综合报 RP0007，器件没有 SSRAM |
| B 共享 SDPB，时钟约束放在读端口 | 4101 | 2448 | 60 | 时钟驱动仍被自动标为 50 MHz |
| C 约束改在分频寄存器 Q | 4101 | 2448 | 60 | 读地址选择出现 3 个 hold 端点，最差 −0.142 ns |
| D 选择信号改到用户时钟下降沿 | 4130 | 2448 | 50 | hold 清零，端口声明初始化产生 EX2478 |
| E 去掉工具忽略的两个端口初始值 | 4130 | 2448 | 50 | 选用 |

布线口径取 `NES4K.rpt.txt`。V3.1.23 的 3986 LUT + 225 ALU 降至 3905 LUT + 225 ALU，空闲 Logic 从 397 增到 478，整机节省 81 个 Logic（1.92%）。BSRAM 都是 2 SP、7 SDPB、1 pROMX9，共 10/10。新增寄存器净值为 11，来自共享模块的 24 位输出、分频和选择的 2 位，扣除旧 TND 的 15 位有效输出。

综合层级取 `NES4K_syn_rsc.xml`。父模块包含子模块。新的混音加法器计入 APU 父层。不同方案即使只改了时钟逻辑，综合器对其他模块的 LUT 映射也会改变。

| 层级 | V3.1.23 LUT | V3.1.24 LUT | V3.1.23 FF | V3.1.24 FF |
|---|---:|---:|---:|---:|
| NES | 2193 | 2113 | 1041 | 1050 |
| APU | 655 | 546 | 304 | 289 |
| APU / lookup | 152 | 50 | 30 | 15 |
| PPU | 845 | 848 | 558 | 558 |
| NES / shared.storage | 0 | 9 | 0 | 24 |
| NESClockGen | 4 | 6 | 6 | 8 |

## 布线后时序

| 时钟 | 目标 MHz | V3.1.23 Fmax MHz | V3.1.24 Fmax MHz |
|---|---:|---:|---:|
| NES / PPU | 5.357 | 7.413 | 7.613 |
| HyperRAM 用户 | 75 | 77.333 | 78.993 |
| HDMI 像素 | 25.2 | 50.557 | 55.209 |

读时钟仅驱动 SDPB 的读端，没有同域寄存器路径可供工具计算独立 Fmax。以下是新增路径和相关端口的最小余量，单位 ns。

| 路径 | setup | hold |
|---|---:|---:|
| 选择寄存器 D | 3.667 | 8.358 |
| B 口地址，含选择信号 | 3.461 | 5.993 |
| PPU 域到读时钟域 | 38.794 | 42.320 |
| A 口写数据 | 86.951 | 2.631 |
| B 口读数据到两组输出寄存器 | 33.450 | 57.087 |

全局 STA 报告 960 个 setup 和 0 个 hold 违例端点，数量与 V3.1.23 相同。TCK 未约束、时钟关系告警仍在，整机时序尚未签核。

## 验证与复现

从实验工作树根目录执行，仿真使用 Verilator 5.055 devel、VS 2022 C++ Build Tools。高云原语测试加载 `gw1n/prim_sim.v`。

```powershell
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
foreach ($name in @('apu_rom','nes_clock_gen','ppu_sprite_pipeline','ppu_top_sprite',
    'ppu_unit_core','ppu_ppudata_stress','ppu_sprite_frame_count','ppu_sprite_window_probe',
    'apu_dmc_trim','hdmi_ecp5','frame_reanchor_end_to_end')) {
    powershell -ExecutionPolicy Bypass -File "$tests\run_${name}_tb.ps1"
    if ($LASTEXITCODE) { throw $name }
}
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

- 高云 SDPB 模型覆盖 6261 次二级 OAM 读回、2356 组共享和本地四通道混音、6293 组完整混音。连续写 OAM 时，实际四通道 APU 与独立查表版本的 35000 个输出逐拍相同，出现 717 次采样值变化。
- 共享 RAM 精灵流水线覆盖 8 个精灵的评估、取数、绘制和第 9 个溢出。另测 PPU 读写、Sprite 0、帧计数、窗口探针和 PPUDATA 的 14 种起始相位。每种相位检查 2072 次事务。
- 分频与重启检查覆盖 100 万个用户时钟周期。APU 基线对照运行 1411798 拍。DMC 关闭、HDMI 和帧重对齐专项通过。
- 另用本机 `powershell -ExecutionPolicy Bypass -File .\build\nrom_shared.ps1` 启用 NES 共享 RAM 参数、实际分频器及高云 SDPB 模型，运行 NROM 启动用例。模拟 0、7、30 拍 PRG 响应等待，检查复位向量、缓存命中和 $2001 渲染使能。临时脚本仅在本工作树保留。
- 最终 E 版重跑共享精灵流水、时钟、混音及 NES 启动专项。部分外围用例在移除端口初始值前完成，本地 PPU 测试走独立存储路径。未执行整个 `test.ps1`。厂商仿真库等仍有位宽告警。

基线报告保存在同级工作树 `../nes323-ppu-area/build/C/`。本轮实验日志和原始报告位于 `build/`，选定的 `build/E/NES4K.fs` 与工程 `NES_TangNano4K/NES/fpganes_4k/impl/pnr/NES4K.fs` 已对照，SHA256 为 `15E9DF7EAECAD121CC9A0F11021BD3EDDE7445C612A6BDB3033BA42474068EBE`。

## 2026-12-24 · E 版无头实板验证

本地提交 `123728d`。Gowin Programmer 以 2.5 MHz 扫描到一颗 GW1NSR-4C（ID `0x0100981B`）。对以上 `build/E/NES4K.fs` 执行 SRAM Program and Verify，写入与读回均达 100%，报告 `Verify success`。User Code 为 `0x00000944`，与位流头一致，Status Code 为 `0x0003B020`。未写 Flash。

使用与 V3.1.23 板测相同的 `pig.NES`，ROM SHA256 为 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`。沿用依赖齐全的 `dist/V3.1.20/load_rom_user1.py`，通道 0，标称 TCK 1 MHz。USER2 在 HOLD、WRITE、READBACK、RESUME 四阶段依次为 `0x10`、`0x30`、`0x10`、`0x00`。18434 个 32 位字（73736 字节）全量回读一致，CPU 暂停解除。

日志在本机 `build/scan_v3.1.24.log`、`build/program_v3.1.24.log` 和 `build/pig_v3.1.24.log`。无头测试验证了位流、加载和回读，未独立采集 HDMI 图像或音频。随后用户确认 V3.1.24 实板工作正常，未逐项记录精灵和音频通道表现。
