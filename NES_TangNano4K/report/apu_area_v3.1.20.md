# V3.1.21 APU 板测验收与 V3.1.20 面积优化记录

2026-12-23，分支 `exp/nes320-apu-area`，基线为第二轮 HDMI 的 `722e1be`。目标器件 GW1NSR-LV4CQN48PC6/I5，Gowin EDA V1.9.11.03 Education。保持双脉冲、三角波、噪声、原混音曲线、16 位 PCM 和 HDMI 音频。DMC 沿用基线的关闭配置。时钟、SDC、CPU、PPU、HyperRAM、JTAG 和 HDMI 均未修改。

## 对照与取舍

综合取 `NES4K_syn_rsc.xml` 的 `nes/gen_apu.apu` 累计值，整机布线取 `NES4K.rpt.txt`。表中所有成功构建的 APU 均为 54 ALU 和 1 BSRAM，整机均为 238 ALU、0 ROM16、10/10 BSRAM。Logic 等于布线 LUT 加 ALU，FF 和 CLS 分开计。各方案的层级映射会连带改变未经编辑的模块，节省量不能按单项相加。

| 方案 | APU LUT | APU FF | 整机 Logic | 整机 FF | CLS / 2304 | 全局 setup / hold |
|---|---:|---:|---:|---:|---:|---:|
| 基线 | 572 | 274 | 4318 | 2663 | 2284 | 973 / 0 |
| B 帧序列 | 591 | 274 | 4346 | 2663 | 2289 | 962 / 0 |
| C 噪声定时器 | 595 | 275 | 4318 | 2664 | 2282 | 968 / 0 |
| BC | 554 | 275 | 4306 | 2664 | 2274 | 965 / 0 |
| BCD 加四路长度编码 | 554 | 275 | 4338 | 2664 | 2283 | 971 / 0 |
| E 噪声计时按两拍分组 | 570 | 274 | 4333 | 2663 | 2283 | 973 / 0 |

## 设计与调试

- A 将 Pulse 表与 TND 表放入同一块真双口 DP。高云模型通过 6293 组混音对照，整机综合却报 `RP0011`，目标器件没有这种 DP 资源。保留原来的单口 SP 和逻辑 Pulse 表。不要仅凭仿真库有 DP 再尝试这个方案。
- B 从全零开始，每个 CE 将 16 位状态左移一位，最低位填入原第 15、13、12、10 位异或后取反的结果。周期为 65535。复位取第 4 步 000F，帧回绕和控制写重启取 0000。7457、14913、22371、29829、37281 分别对应 A345、16CF、460C、0A4A、E9D1。原有模式分支、奇偶延迟和 IRQ 优先级不变。
- C 把噪声定时器改为 12 位移位反馈，抽头 11、10、9、3，周期 4095。对周期 N，从全零前进 `4095 − (N − 1)` 步得到重装值。重装后再走 N−1 步到零，下一拍触发，最长 4068 拍。波形发生器仍用独立的 15 位移位寄存器。
- D 将长度表改成 8 位反馈编码，四路读同一表。BCD 与 BC 的层级 LUT 一样，整机多出 32 Logic。未保留。最初逐拍测试的 32 位循环变量左移后传给 8 位写任务，引发四处 WIDTHTRUNC，已改为显式 5+3 位拼接。BCD 未重跑该对照。
- E 利用所有噪声周期都是偶数的特点，最低位随 CE 翻转，高 11 位每两拍推进一次，抽头为高 11 位的第 10、8 位。重装值从全零前进 `2047 − (N/2 − 1)` 步得到。
- 以前的[扫频补码合并](ppu_apu_area_v3.1.5.md)已造成整机面积上升，本轮没有重复该改动。

## 选用 BC 的实际收益

[RTL](../NES/fpganes/src/apu.v) 只改变帧序列、噪声到期的状态编码。两个序列的全部 65535 和 4095 个状态已在本地枚举，核对了各自的唯一性、回绕、五个帧事件及 16 个预置值。两处全 1 状态都不在正常序列内，沿用同步复位，不额外提供非法状态恢复。修改制式、事件周期或反馈抽头时需要重新生成常量并重新验证。

| APU 层级 | 基线 LUT | BC LUT | 基线 FF | BC FF |
|---|---:|---:|---:|---:|
| APU 自身及未单列的逻辑 | 64 | 57 | 29 | 29 |
| Pulse 1 | 136 | 134 | 63 | 63 |
| Pulse 2 | 144 | 144 | 62 | 62 |
| Triangle | 73 | 72 | 51 | 51 |
| Noise | 104 | 99 | 54 | 55 |
| 混音查表与求和 | 51 | 48 | 15 | 15 |
| 合计 | 572 | 554 | 274 | 275 |

APU 少 18 LUT（3.15%），多 1 FF。整机布线由 4080 LUT + 238 ALU 降到 4068 LUT + 238 ALU，空闲 Logic 从 290 增至 302，空闲 CLS 从 20 增至 30。仍然没有空闲 BSRAM。Pulse 两路仍占 278 LUT，下一轮可优先研究扫频可变移位器的实现，保留两路取负差异、溢出静音及同拍写入优先级。

## 时序和位流

| 域 | 目标 MHz | 基线 Fmax MHz | BC Fmax MHz |
|---|---:|---:|---:|
| NES / PPU（含 APU） | 5.357 | 6.833 | 6.685 |
| HyperRAM 用户时钟 | 75 | 75.156 | 75.081 |
| HDMI 像素时钟 | 25.2 | 52.495 | 57.208 |

三个域的域内 setup 和 hold 违例端点均为 0。HyperRAM 用户域余量仅 0.081 MHz。全局 965 个 setup、0 个 hold 违例端点，TCK 未约束和时钟关系告警仍在，STA 未签核。最终 `NES4K_tr_content.html` 展示的 setup 路径中，30 条负裕量记录涉及 APU，均从 HyperRAM 用户域到 NES 域。最差一条从 `memory/gowin_bridge/rword_16_s0/Q` 到 `nes/gen_apu.apu/Sq1/LenCtr_2_s0/D`，关系 13.333 ns，数据延迟 45.133 ns，slack −31.109 ns。基线也有同类路径，最差为 −33.063 ns。这里统计的是报告列出的路径，不能据此推断所有违例端点的构成。本轮未添加例外或改变这条数据通路。

基线留在同级工作树 `../nes320-hdmi-area2/build/FHJK-full/`。本轮各方案的源码、日志和报告保存在本机 `build/<方案>/`。BC 补充注释后复建至 `build/final/`，两次位流共 784 行，仅第 19 行生成时间不同。最终 `build/final/NES4K.fs` 与工程输出 SHA256 相同，均为 `C97546D20CCBD690E19DFCAD9879A3FFF02AEE621F2B7E53702D5781198B74CE`。该 APU 位流已于 2026-12-23 写入 Tang Nano 4K 易失 SRAM 并完成 Gowin Program/Verify。复用 JTAG USER1 加载 Pig 后，18434 个 32 位字逐字节回读一致。屏幕显示 Pig 标题菜单，用户确认运行正常。未写 Flash。位流 SHA256 为 `C97546D20CCBD690E19DFCAD9879A3FFF02AEE621F2B7E53702D5781198B74CE`，Pig ROM SHA256 为 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`。USER1 工具请求 1 MHz TCK，实测频率未记录。原始下载日志保存在本地 `build/apu_board_20261224/`。

## 复现

在实验工作树根目录执行。逐拍对照要求本地 Git 保留 `722e1be`，脚本会从该提交提取整份原版 APU 并重命名各模块，其他测试不依赖历史提交。

```powershell
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_rom_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_dmc_trim_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1"
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

新版逐拍对照通过 887510 拍，含 8505 次四分之一帧使能、8461 次半帧使能、8 次 IRQ 上升沿。覆盖四步和五步模式、32 个长度索引、复位、CE 停顿、随机寄存器访问，以及五个帧事件各自前一拍、同拍和后一拍写 `$4017`。逐拍比较四路输出、噪声波形寄存器、PCM、状态、IRQ、奇偶相位和帧脉冲。行为混音表与高云原语另行对照。该测试以基线行为为标准，不能证明原版 APU 与真实主机所有边界行为一致。

最终五项回归均通过，日志在 `build/regression/`。定时器专项覆盖双脉冲、静音边界、扫频溢出及 16 档噪声的两种反馈模式。高云 SP 混音原语通过 6293 组输入对照，DMC 裁剪回归通过 35038 拍，HDMI 光栅、音频包、ACR、AVI、48 kHz 及 PCM 邮箱检查通过。HDMI 仿真仍有位宽告警。全仓库回归未执行。
