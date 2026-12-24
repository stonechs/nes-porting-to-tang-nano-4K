# V3.1.20 HDMI 第二轮面积优化

2026-12-23 · `exp/nes320-hdmi-area2` · GW1NSR-LV4CQN48PC6/I5 · Gowin EDA V1.9.11.03 Education

本轮以 [上轮实板确认的版本](hdmi_area_v3.1.20.md) `0183c92` 为基线。上轮的四槽加首样本暂存、BCH 顺序移出和整包有效位都保留。640×480、800×525、25.2 MHz 像素时钟、126 MHz 串行时钟、三路 OSER10、48 kHz 双声道封包、ACR、AVI、AIF、SPD 和四声道 APU 均保留。未改约束、时钟、CPU、PPU、存储控制器或 JTAG。

## 设计依据

### F · 利用实际输入范围简化 TMDS

[顶层](../NES/fpganes/src/NES_TN4K.v) 的游戏画面来自 RGB444，每路低四位为零。彩条、测试图和诊断标记各通道取 00 或 FF。每条通道共 17 种合法输入。[编码器](../NES/fpganes/src/hdmi_ecp5/hdmi_tmds_channel.v) 用 `RGB444_BARS` 显式选择这条路径，默认仍支持 RGB888。**以后若增加任意八位颜色、渐变、插值或把高四位复制到低四位，需要关闭该参数或重新验证输入范围。**

把第一拍保存的低八位统一为按默认极性输出的值 `u`。XOR 模式下它等于原来的 `q_m[7:0]`，XNOR 模式下取反。令 `d = popcount(u) − 4`。

| 输入 | 原模式 | u | d |
|---|---|---|---:|
| 00、10、…、E0 | XOR | 高四位为输入高四位从低到高的前缀异或，低四位全零 | −4 至 0 |
| F0 | XNOR | 05 | −2 |
| FF | XNOR | 00 | −4 |

所有合法值均满足 `d ≤ 0`。第二拍仅在累计偏差为负且 d 非零时反向输出。默认极性累加 d，反向时 XOR 模式累加 `1 − d`，XNOR 模式累加 `−1 − d`。保留原两级寄存器、控制码、保护带、TERC4 和非视频期归零逻辑。原累计量从零开始，非负时最多减 4，负时最多加 5，因此范围为 −4 至 +4。

### H · 采样时计算 PCM 奇偶校验

在 [包选择器](../NES/fpganes/src/hdmi_ecp5/ecp5_picker_fixed.v) 输入端先分别归约左右声道 PCM，将两个校验位与该对样本一起写入暂存和四个槽。发包时再与当时的 IEC 60958 声道状态位异或。V、U 均为零。实际 4K 顶层左右同源，综合可合并为每槽一位，代价为 5 FF。测试采用两路独立数据，避免左右校验误接被掩盖。

### J · 在 192 帧边界直接回零

每个 ASP 固定发送四帧。原计数值 188 之后为 192，由样本模块把 192～195 映射到 0～3，下一包取 4。本轮改为 188 之后取 0，下一包仍取 4。B 位、声道状态和校验保持一致。若未来允许不足四帧的包，需要同时修改此递增逻辑。

### K · 使用 10 位光栅计数

4K 顶层传入 `COUNTER_WIDTH=10`，端口高位补零，维持现有行缓冲坐标接口。水平最大 799，垂直最大 524，固定帧高输入为 0。通用模块默认 12 位。改变光栅时应重新核对所有计数和消隐边界。

## 独立综合筛选

沿用上轮 ABD 独立顶层和测试输入，重新综合基线得到相同的 475 LUT、27 ALU、300 FF。仅比较 `sample_tx`，不含探针的 15 个 LUT。名称中的字符表示组合，表中各项均有本机输入快照。

| 目录 | 变化 | LUT | ALU | FF | 结论 |
|---|---|---:|---:|---:|---|
| ref | 上轮 ABD | 475 | 27 | 300 | 基线 |
| F | RGB444 加彩条 | 440 | 27 | 294 | 保留 |
| F2 | F 上另存反向偏差 | 444 | 27 | 303 | LUT、FF 均增加 |
| FG | 按 PCM 两位一组先选索引再选声道 | 445 | 27 | 294 | 比 F 多 5 LUT |
| FH | 提前计算 PCM 校验 | 430 | 27 | 299 | 进入整机比较 |
| FHJ | 再简化音频帧回绕 | 423 | 27 | 299 | 进入整机比较 |
| FHJK | 收窄光栅计数 | 431 | 25 | 297 | 检查整机坐标逻辑映射 |
| FHJL | 固定信息帧和 ACR 预排为 9 位列，按类型并行选择 | 421 | 27 | 299 | 仅省 2 LUT，包选择和组装合计从 210 降至 204，暂不引入额外列阵 |
| FHJM | 用 TERC4 复用蓝色数据保护带和蓝红视频保护带 | 440 | 27 | 306 | 比 FHJ 多 17 LUT、7 FF |

L 的组装器从 152 降到 109 LUT，但选择器从 58 增到 95 LUT。上游和下游要合计比较。F2、G、L、M 在相同工具链和输入约束下不必重复。独立综合只用于筛选，未对这些中间组合逐一判定功能。

## 整机综合与布线

| 组合 | HDMI LUT / ALU / FF | 布线 Logic | FF | CLS | 像素 Fmax MHz | RAM 用户 Fmax MHz | PPU Fmax MHz | 全局 setup / hold |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 上轮实板版 | 454 / 27 / 300 | 4367 | 2666 | 2279 | 51.262 | 75.884 | 6.857 | 967 / 0 |
| FHJ | 415 / 27 / 299 | 4367 | 2665 | 2289 | 54.859 | 75.148 | 6.894 | 978 / 0 |
| FHJK | 407 / 25 / 297 | 4318 | 2663 | 2284 | 52.495 | 75.156 | 6.833 | 973 / 0 |
| FJK | 422 / 25 / 292 | 4399 | 2658 | 2292 | 47.038 | 75.184 | 7.424 | 970 / 0 |
| FHJKN | 409 / 25 / 297 | 4333 | 2663 | 2291 | 58.028 | 75.546 | 7.125 | 965 / 0 |

**选用 FHJK。** 四个新组合中，HDMI LUT、整机 Logic 和 CLS 均最低。相对上一轮，HDMI 减少 47 LUT、2 ALU 和 3 FF。对比最初 V3.1.20 的 587 LUT，累计减少 180 LUT，约 30.7%。本轮优先节省逻辑资源，若目标改为最大化空闲 CLS，应保留上轮位流作为对照。

FJK 去掉提前校验。FHJKN 在 FHJK 基础上把 TMDS 的 `d != 0` 换成直接取符号位，合法输入范围内两者等价。相同的 GPRJ、过程配置、SDC、顶层和器件下，选择以 HDMI 和整机资源为主要依据，同时检查像素域时序、CLS 和剩余风险。

| 整机综合层级 | 上轮 LUT | FHJK LUT | 上轮 FF | FHJK FF |
|---|---:|---:|---:|---:|
| 选择器，含 ACR | 53 | 58 | 103 | 108 |
| 封包组装器 | 168 | 142 | 45 | 45 |
| TMDS 蓝 / 绿 / 红 | 71 / 58 / 57 | 59 / 49 / 48 | 92 | 86 |
| HDMI 其他计数及控制 | 47 | 51 | 60 | 58 |
| **sample_tx** | **454** | **407** | **300** | **297** |
| 单列的 PCM 跨域桥 | 11 | 11 | 49 | 49 |

FHJ 的 HDMI 节省 39 LUT，但未改动的 `nes` 层级从 2271 增至 2312 LUT，整机最终持平。FHJK 独立综合比 FHJ 多用 8 LUT，整机中 HDMI 却少用 8 LUT。这是综合映射和优化边界变化的结果，不能把整机差额全部归给计数器。

FHJK 布线为 4080 LUT + 238 ALU，合计 4318 / 4608 Logic，2663 / 3456 FF，2284 / 2304 CLS，10 / 10 BSRAM，3 路 OSER10。与上轮相比，Logic 空余量从 241 增至 290，**空闲 CLS 从 25 降至 20**。打包效率存在波动，不能保证能再放入 290 个任意逻辑单元。像素域内 setup、hold 违例均为 0。75 MHz 的用户时钟仅余 0.156 MHz，同域满足目标，全局仍有跨域风险。

## 验证与调试

对照测试从 Git 提取 V3.1.20 原版 `3fb858c` 的 HDMI 顶层、包选择器、组装器、TMDS 编码器和音频样本封包模块，分别重命名。防止参考端误用本次改过的编码器或校验逻辑。未改模块两边共用。OSER10 保留仿真桩，比对点位于串化器之前。

- 旧激励移位时，相邻像素共享输入比特。第一轮双帧比对没有发现码字差异，但在累计偏差 +3 时，输入覆盖掩码只有 `130ff`。改为固定种子的 xorshift32，对蓝通道记录 17 种合法输入与 −4 至 +4 共 153 种组合，三路均检查累计偏差和 10 位码字。
- 原右声道由左声道异或 `A3C5` 得到，掩码恰好有偶数个 1，导致左右 PCM 奇偶相同。改用独立变化的右声道数据，逐槽核对 4 对样本，数据岛逐拍比对 9 位封包数据和有效期。
- 固定配置使用 10 位计数、RGB444 加彩条、紧凑缓冲。通用配置使用 12 位计数、RGB888、双缓冲。每次比对覆盖两帧，共 840000 像素周期和 399 个完整 ASP，跨过多个 IEC 60958 块边界。
- FJK 和 FHJKN 的首次额外构建复制了 GPRJ、Tcl 和源码，漏带 `impl/project_process_config.json`，输出成 `fpganes_4k.fs`，脚本因此报 `Gowin did not produce NES4K.fs`。过程配置还会影响优化选项。排除两个 `*-run` 目录的结果，补齐配置后在 `*-match` 下重跑。以后复制工程须带上 Git 跟踪的过程配置。
- 本轮未下载单板。上一轮 Pig 实板结果仅适用于 `0183c92` 的 RTL。建议用本轮候选位流检查启动彩条、游戏画面、声音及长时间稳定性。TCK 未约束和时钟关系告警仍在，全局 STA 未签核。

## 复现

在本轮工作树根目录运行。基线对照依赖本地 Git 中的 V3.1.20 提交。

```powershell
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1" -CompareBaseline -Generic
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_simple2x_scaler_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_frame_reanchor_end_to_end_tb.ps1"
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

独立综合进入对应的 `build/<目录>`，执行 `& 'C:\Gowin\Gowin_V1.9.11.03_Education_x64\IDE\bin\gw_sh.exe' probe.tcl`。该命令只执行综合。各组源码、报告、位流及 `build/regression2` 日志只存本机，保留原数据供复查。整机综合查 `NES4K_syn_rsc.xml` 的 `sample_tx` 累计值，布线查 `NES4K.rpt.txt`，时序查 `NES4K_tr_content.html`。


最终 FHJK 的五项回归及 Gowin 整机构建均通过。位流在本工作树 `build/FHJK-full/NES4K.fs`，对应的顶层和 HDMI 源码与工作树逐文件校验一致。SHA256 为 `E86C1DF74CE2318AC40AAE3B5470650134754B12DD8C923D62A48A69B4EAFFD9`。上轮基线使用同配置留存的 `../nes320-hdmi-area/build/hdmi/candidate/`。本轮整机对照目录为 `FHJ-full`、`FHJK-full`、`FJK-match` 和 `FHJKN-match`，额外两组在各自目录执行同一份 `build.ps1`。
