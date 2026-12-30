# V3.1.20 HDMI 编码和封包优化记录

2026-12-23 · 基线 `3fb858c` · 实验分支 `exp/nes320-hdmi-area` · Gowin V1.9.11.03 Education · GW1NSR-LV4CQN48PC6/I5

## 设计目标和边界

减少 `NES_TN4K.sample_tx` 的 LUT、寄存器和最终 CLS 占用。保留 640×480、800×525、25.2 MHz 像素时钟、126 MHz 串行时钟、三路 TMDS、48 kHz 16 位双声道封包、ACR、AVI、AIF、SPD、BCH 和原有时序约束。顶层左右声道仍接同一份 NES PCM。四声道 APU、Gowin HyperRAM、CPU、PPU、JTAG 和行缓冲不改。

## 整机实测

**保留 A、B、D。** 整机综合中 HDMI 少用 133 LUT（22.7%）和 51 个寄存器。布线后整机少用 130 Logic，空闲 CLS 从 7 增至 25，BSRAM 仍然用满。未升级正式版本。

| 整机综合层级 | 基线 LUT | 优化 LUT | 变化 | 基线 FF | 优化 FF |
|---|---:|---:|---:|---:|---:|
| 包选择器（含 ACR） | 63 | 53 | −10 | 154 | 103 |
| 封包组装器 | 287 | 168 | −119 | 45 | 45 |
| TMDS 蓝、绿、红 | 68 / 60 / 56 | 71 / 58 / 57 | +2 | 92 | 92 |
| HDMI 自身的计数、控制等 | 53 | 47 | −6 | 60 | 60 |
| **sample_tx 合计** | **587** | **454** | **−133** | **351** | **300** |
| 独立的 PCM 跨域桥 | 11 | 11 | 0 | 49 | 49 |

两版 HDMI 均使用 27 ALU。保留原 TMDS 源码。综合映射对上下文敏感，未改源码的层级也有起伏，例如 NES 总计 2265 → 2271 LUT，memory 为 930 → 931 LUT。APU 仍为四声道，寄存器保持 274 个，BSRAM 保持 1 块。

| 布线后指标 | 基线 | 优化 | 变化 |
|---|---:|---:|---:|
| Logic / 4608 | 4497 | 4367 | −130 |
| LUT | 4257 | 4127 | −130 |
| ALU | 240 | 240 | 0 |
| FF / 3456 | 2717 | 2666 | −51 |
| CLS / 2304 | 2297 | 2279 | −18 |
| BSRAM / 10 | 10 | 10 | 0 |
| OSER10 | 3 | 3 | 0 |
| 像素域 Fmax，目标 25.2 MHz | 41.183 MHz | 51.262 MHz | +10.079 MHz |
| 像素域内 setup / hold 违例端点 | 0 / 0 | 0 / 0 | 0 |
| 全局 setup / hold 违例端点 | 967 / 0 | 967 / 0 | 0 |

单次布线结果不保证每次重复构建都提高 Fmax。TCK 未约束和时钟关系告警仍在，整机尚未时序签核。

综合层级看 `NES4K_syn_rsc.xml` 的 `T_Lut`、`T_Alu`、`T_Register`。父级含子级，不能再累加。顶层单列的 `audio_bridge` 在 `sample_tx` 之外。最终资源使用 `NES4K.rpt.txt`，时序使用 `NES4K_tr_content.html`。布局布线会重新映射逻辑，层级 LUT 差额不能直接当成整机节省量。

## 方案设计

### A · 一组四个样本加一个首样本暂存

原代码已经避免了第三组复制，但每条输出位仍需要从两组缓冲选择。现在由 [4K 顶层](../NES/fpganes/src/NES_TN4K.v) 选择 `COMPACT_AUDIO=1`。[HDMI 模块](../NES/fpganes/src/hdmi_ecp5/ecp5_hdmi_fixed.v) 默认保留双缓冲，并对行总长、可见宽度和采样率做编译期判断。[封包选择器](../NES/fpganes/src/hdmi_ecp5/ecp5_picker_fixed.v) 的四个位置一直直接连接音频包，另一个位置暂存下一组首样本。每个位置存一对左右声道，实际顶层的相同输入及低八位补零可由综合器合并。

| 相对第 4 个样本到达的拍数 | 操作 |
|---:|---|
| 0 | 组满，等待发送。若恰逢包起点，当前沿只能看到上一拍的 ready |
| 525 | 下一组样本 0 进入暂存，保持旧包四个样本 |
| ≤768 | 旧包最晚完成读取 |
| 1050 | 同拍将暂存值写入位置 0、新样本写入位置 1，余量 282 拍 |
| 1575、2100 | 写位置 2、3，再次组满 |

每行的四个包起点是 654、686、718、750。跨行最长间隔为 800 + 654 − 750 = 704 拍。包长 32 拍，ACR 每 48 个样本发一次，优先级高于音频样本包。最坏等待包括一个 ACR 和本包，共 704 + 32 + 32 = 768 拍。若 ACR 占用行末最后一个位置，先等待至多 32 拍再跨行，界限相同。其他信息帧优先级均低于样本包。

以下 Python 枚举所有相位。两帧内前 399 个完整已发包按实际节拍推算，有 99 包超过 525 拍，最大为 719 拍。不要直接删掉首样本暂存。改变包优先级、缩减包槽、改变像素时钟或采样节拍后，要重新证明最晚读完时间小于两个样本间隔，不能只看参数值。

```python
slots = (654, 686, 718, 750)
def delay(x, acr):
    future = [800*n+s for n in range(3) for s in slots if 800*n+s > x]
    return future[int(acr)] - x + 32

assert [max(delay(x, a) for x in range(800)) for a in (0, 1)] == [736, 768]
times = [delay((2100*i-1) % 800, i % 12 == 0) for i in range(1, 400)]
assert (max(times), sum(t > 525 for t in times)) == (719, 99)
```

### B · BCH 校验寄存器按顺序移出

[封包组装器](../NES/fpganes/src/hdmi_ecp5/hdmi_packet_assembler.v) 仍保留 5 组 8 位校验寄存器和 5 位计数器。头部在 0～23 拍更新校验，24～31 拍输出最低位。子包在 0～27 拍每拍处理两位，28～31 拍输出最低两位。校验阶段把输出位接回 `next_ecc` 的输入，反馈异或为零，寄存器只右移。第 31 拍后五组寄存器自然清零，支持连续包。去掉了按索引取校验位的多路选择和包尾额外清零条件。多项式、位序、校验长度和包时长不变。

### D · 固定完整音频包的有效位

调度器只在组满后选择 ASP，四个有效位固定为 `1111`。未组满时依然不会选择 ASP，空包仍由包类型选择。将来若支持不足四个样本的部分包，必须恢复逐样本有效位。

## 逐项试验与停止条件

下面是独立 HDMI 综合，统一采用相同的双声道同源 PCM、RGB444 低位补零和启动彩条输入。独立顶层和整机优化边界不同，只在表内横向比较。每个名称代表累计改动，C2 含 C。中间方案用于面积筛选，功能回归和整机布线针对最终组合。

| 目录 | 相对上一步的改动 | LUT | ALU | 寄存器 | 决策 |
|---|---|---:|---:|---:|---|
| ref | V3.1.20 | 618 | 27 | 351 | 独立基线 |
| A | 五个样本位置 | 545 | 27 | 301 | 保留，省 73 LUT、50 FF |
| AB | A 上改 BCH | 497 | 27 | 301 | 保留，再省 48 LUT |
| ABC | AB 上把 TMDS 的 XNOR 判决改为统计高七位中是否至少有四个 1 | 497 | 27 | 301 | 不采用，总量未降 |
| ABC2 | ABC 上共享翻转判决，按符号和偏置更新 DC 平衡 | 482 | 39 | 301 | 不采用，少 15 LUT 但多 12 ALU，独立净省 3 Logic |
| ABD | 回到 AB，固定四个有效位 | 475 | 27 | 300 | 保留，相对 AB 再省 22 LUT、1 FF |
| ABDE | ABD 上将包头和子包补零至 32/64 位，以原始计数直接索引 | 488 | 27 | 300 | 不采用，增加 13 LUT |

A 没动 BCH 源码，独立综合的 assembler 行仍从 311 降至 250 LUT。这说明综合器会把上游数据选择逻辑计入下游层级，不能把原整机 287 LUT 全归给 BCH。加密网表没有提供逐个 LUT 的可读归属，此处采用对照综合归因。

后续同工具、同输入条件下直接从 ABD 开始。已有的九位包选择、固定 N=6144/CTS=25200、左右声道同源和 OSER10 串化也无需重复实施。只有映射工具、输入范围或结构改变时再复测 C、C2、E。若继续优化，可单测固定信息帧按包位置生成九位常量的实现，保留 SPD/AVI/AIF 的内容和发送时机，先核实是否已被常量折叠。

## 验证与调试

- 重新构建基线，综合资源 XML 与原工作树完全相同，基线位流与原文件逐行比较只有 `Created Time` 注释不同。
- Verilator 默认回归通过，覆盖两帧的光栅、同步信号、每 525 拍的采样节拍、PCM 邮箱和包类型。测试刻意让左右声道不同，检查所有四对样本，避免左右误接被实际的同源 PCM 掩盖。
- `-CompareBaseline` 从基线提取三个变更模块，同步驱动伪随机 RGB 和上述 PCM。840000 个像素周期内，三路串化前的 10 位 TMDS 码字与基线相同，数据岛内每拍 9 位数据相同，共检查 399 个 ASP。其余未改模块由两边共用。此模式需要 Git 中存在基线提交。
- 独立符号测试覆盖 10265 拍视频、控制、TERC4、保护带，另用 12 组随机包核对 BCH。Icarus 的 vvp 运行异常退出（0xC0000005），未得出 RTL 结论。相同测试经 Verilator 和 VS C++ 编译运行通过。未查明 vvp 异常原因，后续优先用项目的 Verilator 流程。
- 通用双缓冲（`COMPACT_AUDIO=0`）同样通过 840000 拍和 399 个 ASP 的基线对照。Simple2x、帧重对齐、Sprite 0、精灵溢出、名称表下降沿、PPUDATA 压力、CHR 写入窗口七项回归全部通过。日志在 `NES_TangNano4K/NES/fpganes_4k/impl/sim/display_regression/`。
- OSER10 使用仿真桩。逐拍对照覆盖串化前的码字。

### 2026-12-23 实板验证

本次使用提交 `cb9617f` 对应的 `candidate/NES4K.fs`，完整 SHA256 见下表。原始日志保存在本机 `build/hdmi/board_cb9617f/`。

- **下载校验**　GW1NSR-4C，ID `0x0100981B`。Gowin Programmer 以 2.5 MHz 执行 SRAM Program and Verify，回读校验通过，未写 Flash。
- **数据通路**　使用 [当时的诊断脚本](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.40/NES_TangNano4K/diagnostics/gowin_hyperram_cpu/nrom_prg_to_chr.py) 生成三组不同的 PRG 数据，每轮 USER1 写入并比对 18434 个字。CPU 从 PRG 分散读取，经 PPU 写入 CHR，三轮各 256 字节，共 768 字节全部匹配。三轮回读前八字节分别是 `1888fb08fb387a38`、`0a8320e89b9d9dc2`、`4378ba772f77428b`。
- **游戏验证**　加载本机 `pig.NES`，18434 个字全量回读匹配，恢复运行后 USER2 为 `0x00`，虚拟手柄已重新打开。用户现场确认运行正常。
- **验证范围**　未独立测量 HDMI 差分信号、音频电平或长时间稳定性。全局 STA 仍有 967 个 setup 违例端点。

### 复现命令

在实验工作树根目录执行。完整构建使用原 `fpganes_4k.gprj`、`run_all.tcl` 和 SDC。要复现基线，请在单独的 `3fb858c` 工作树运行相同的构建命令。

```powershell
$tests = '.\NES_TangNano4K\tests'
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1"
foreach ($case in 'simple2x_scaler','frame_reanchor_end_to_end','ppu_sprite0_reanchor','ppu_overflow_reanchor','ppu_nametable_falling_edge','ppu_ppudata_stress','chr_write_window') {
    powershell -ExecutionPolicy Bypass -File "$tests\run_${case}_tb.ps1"
    if ($LASTEXITCODE) { throw $case }
}
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

另外两项使用本机临时副本。符号测试来自原工作树未跟踪的测试文件，修改副本中的源码路径和编译目录。双缓冲对照只把被测配置切到 `COMPACT_AUDIO(0)`，并调整副本路径。两者均在 `impl/sim` 下独立编译，未纳入 Git。

```powershell
$sim = '.\NES_TangNano4K\NES\fpganes_4k\impl\sim'
powershell -ExecutionPolicy Bypass -File "$sim\hdmi_symbols_external\run_hdmi_symbols_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$sim\hdmi_compact_off\run_hdmi_ecp5_tb.ps1" -CompareBaseline
```

### 本机调试存档

`build/hdmi/` 位于实验工作树，未纳入 Git。其下 `baseline/` 和 `candidate/` 保存两次整机的报告、构建日志和位流。中间方案各有独立目录，保存当时的 `rtl/`、`probe.v`、`probe.tcl`、`syn.log` 和 `impl/gwsynthesis/project_syn_rsc.xml`。复查时从相应目录运行下列命令，不要用最新 RTL 覆盖历史输入。独立综合以 `probe` 为顶层，`run syn` 只综合，不布线。

```powershell
& 'C:\Gowin\Gowin_V1.9.11.03_Education_x64\IDE\bin\gw_sh.exe' probe.tcl
```

| 本次构建 | NES4K.fs SHA256 |
|---|---|
| baseline | `319bfa0a09319ce601f7dead26e96d4c77047df65da6b84b3fcd525f69f43832` |
| candidate | `5b24a9be9ee2c9b6754ca4bf0af531bf0b0eaaf6e67e847069d2f9d82418e257` |
