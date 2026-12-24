# V3.1.22 双 Pulse 扫频复用

2026-12-23，在 `exp/nes322-pulse` 从 V3.1.21 板测记录 `6a5b8cc` 开始。该记录对应的 RTL 为 `128d4a9`，当时工程文件 VERSION 仍是 V3.1.20。本轮按已验收版本加一。对照取同器件 GW1NSR-LV4CQN48PC6/I5、同 Gowin V1.9.11.03 Education、同四通道配置和时钟。DMC 继续关闭。

## 方案和取舍

综合取 `NES4K_syn_rsc.xml` 的 `nes/gen_apu.apu` 累计值。布线取 `NES4K.rpt.txt` 的 Logic、FF 及空闲 CLS，Logic 包含 LUT 和 ALU。每组均使用 10/10 BSRAM。全局 setup 和 hold 是违例端点数。

| 方案 | APU LUT | APU ALU | APU FF | 整机 Logic | 整机 FF | 空闲 CLS | setup / hold |
|---|---:|---:|---:|---:|---:|---:|---:|
| V3.1.21 | 554 | 54 | 275 | 4306 | 2664 | 30 | 965 / 0 |
| S 空闲拍复用 | 560 | 49 | 287 | 4305 | 2676 | 16 | 973 / 0 |
| P 两路独立 10 位移位 | 584 | 54 | 275 | 4331 | 2664 | 15 | 970 / 0 |
| ST 空闲拍复用加定时器分位 | 555 | 50 | 286 | 4371 | 2675 | 16 | 952 / 0 |
| H 半周期复用，逻辑放在 APU 内 | 538 | 43 | 289 | 4269 | 2678 | 20 | 975 / 0 |
| HT 半周期复用加定时器分位 | 536 | 44 | 288 | 4295 | 2677 | 26 | 951 / 0 |
| R 独立 PulseSweep 模块 | 531 | 43 | 289 | 4281 | 2678 | 31 | 970 / 0 |
| RG 借用 APU 奇偶相位 | 536 | 43 | 288 | 4286 | 2677 | 21 | 964 / 0 |

选 R。H 虽然比 R 少 12 个 Logic，但额外占用 11 个 CLS。R 保留 31 个空闲 CLS，且扫频器方便单独核算、验证。S 空闲时算第一路，使能时算第二路，第二路还要用独立阈值表实时判断溢出，收益被抵消。P 将零移位单独译码，其他档先固定右移一位再移剩余位，额外选择逻辑使面积上升。T 将每次重装为奇数的定时器分成最低位翻转和高位递减。两次叠加 T 都增大整机 Logic。RG 由 APU 奇偶位启动计算，能少一个寄存器，但整机及 CLS 均逊于 R。不再单独尝试[旧版补码合并](ppu_apu_area_v3.1.5.md)。表中候选用于面积筛选，仅最终方案执行全部五项专项回归。

## 数据通路与资源归属

[PulseSweep](../NES/fpganes/src/apu.v) 使用同一个 NES 时钟。上升沿后相位翻转，先选择 Pulse 1。下降沿保存 12 位结果并同步相位，转到 Pulse 2。下个上升沿两个通道同时取各自的目标，混音器锁存该拍输入。两路计数器、扫频分频器、包络和写入优先级仍各自独立。相位不依赖 CE，允许 CE 连续或暂停。复位时两个周期清零，通道静音。

正扫频目标为 P + (P >> S)。负扫频时对移位值逐位取反，第二路额外加 1，因此第一路减去移位值再减 1，第二路只减移位值。负扫频的最高进位不参与静音判断，写回只取低 11 位。正扫频在 S=0 或扫频关闭时依然检查溢出，P 小于 8 静音。两条组合采样线只保证在上升沿采样窗口有效，不能在前半拍另接异步输出。PCM 接口维持原有拍数。

| 模块 | 原 LUT | 现 LUT | 原 ALU | 现 ALU | 原 FF | 现 FF |
|---|---:|---:|---:|---:|---:|---:|
| Pulse 1 | 134 | 107 | 11 | 0 | 63 | 63 |
| Pulse 2 | 144 | 101 | 11 | 0 | 62 | 62 |
| 共享扫频器 | 0 | 53 | 0 | 11 | 0 | 14 |
| 两路合计 | 278 | 261 | 22 | 11 | 125 | 139 |
| 整个 APU | 554 | 531 | 54 | 43 | 275 | 289 |

两路合计少 17 LUT 和 11 ALU。新增 12 位第一路目标寄存器和两个相位寄存器。整机布线由 4068 LUT + 238 ALU 变为 4056 LUT + 225 ALU。未编辑层级也会随映射变化，不能将综合层级差值直接相加当成整机收益。

## 时序

[SDC](../NES/fpganes_4k/src/NES4K_V1_0_120.sdc) 增加四条报告命令，分别检查扫频器的寄存器输入、输出及 setup、hold，未加时序例外。半周期预算 93.333 ns。上升沿到下降沿最差 setup 从 Sq1/Period[8] 到 saved_target[5]，数据延迟 12.557 ns，余量 80.644 ns。下降沿到上升沿从 saved_phase 到 lookup/pulse_q[7]，数据延迟 23.395 ns，余量 69.270 ns。四组报告中 hold 最小余量 2.462 ns。

| 域 | 目标 MHz | 原 Fmax MHz | 现 Fmax MHz |
|---|---:|---:|---:|
| NES / PPU | 5.357 | 6.685 | 7.144 |
| HyperRAM 用户 | 75 | 75.081 | 78.972 |
| HDMI 像素 | 25.2 | 57.208 | 60.330 |

三个域的域内 setup 和 hold 违例均为零。全局 setup 违例端点增加 5 个至 970，hold 为零。TCK 未约束和时钟关系告警仍在，整机时序未签核。

## 复现和验证

在本工作树根目录执行以下命令。逐拍测试沿用本地 Git 提交 `722e1be` 的参考 APU，覆盖此前的帧序列和噪声改动。该提交的 Pulse 实现与 V3.1.21 一致。

```powershell
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_rom_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_dmc_trim_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1"
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

最终五项回归均通过。逐拍比较共 1,411,798 拍，覆盖 41,273 个四分之一帧使能、41,229 个半帧使能和 8 次 IRQ 上升沿。定时器专项包含两路 Pulse、静音边界与噪声 16 档。混音查表通过 6,293 组输入，DMC 裁剪及四通道输出通过 35,038 拍。HDMI 专项验证 640×480 光栅、音频包、ACR、AVI、48 kHz 及 PCM 邮箱。日志在 `build/regression/`。Gowin 仿真库、混音测试和 HDMI 的既有告警仍在。未运行全仓库回归。

最终逐拍对照在上升沿之前检查两路目标低 11 位、有效频率和混音输入，上升沿后检查周期寄存器、PCM、帧中断及其他通道。每路遍历 2048 个周期、8 档移位和两种方向共 32768 组，包含 CE 停顿及半帧使能与 CPU 写同拍。对照基线通过不代表与物理 NES 在所有边界上等价。

本机对照基线保存在同级工作树 `../nes320-apu-area/build/final/`。候选、日志和报告保存在本工作树 `build/<方案>/`。最终复建位流 `build/Rfinal/NES4K.fs` 与工程输出一致，SHA256 为 `B83175E71B1BE64F52B0E008747B5CFBB1DE14D88F600C02A3866A28EE8BCBF8`。未上板、未合入主线。

## V3.1.22 实板无头验证

2026-12-23，使用 Gowin Programmer 命令行将 `build/Rfinal/NES4K.fs` 通过 SRAM Program 写入 GW1NSR-4C。操作进度到 100%，报告 User Code `0x00009F8A`，未选择 Flash 操作。位流 SHA256 为 `B83175E71B1BE64F52B0E008747B5CFBB1DE14D88F600C02A3866A28EE8BCBF8`。

随后用仓库 USER1 命令行 ROM 工具加载 `pig.NES`。工具暂停 CPU，写入后对 18434 个 32 位字逐字节回读，全量匹配。ROM SHA256 为 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`。命令日志为 `build/program_v3.1.22.log` 和 `NES_TangNano4K/dist/build/jtag_word_loader_cli_logs/load-20261223-221613.log`。TCK 工具设定标称 1 MHz，未物理测量。本轮为无头验证，没有采集或判读 HDMI 画面及声音。
