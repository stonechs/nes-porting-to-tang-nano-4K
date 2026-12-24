# V3.1.23 · PPU 二级 OAM 与四通道混音表

基线为 V3.1.22 板测记录 `dc7e5b7`，分支 `exp/nes323-ppu-area`。2026-12-23 23:49（本机）开始。使用 Gowin V1.9.11.03 Education、GW1NSR-LV4CQN48PC6/I5、相同工程和时钟。保留 CPU、PPU、四通道 APU、HDMI 音频、JTAG 及 Gowin HyperRAM，DMC 延续关闭配置。

## 设计

[SpriteRAM](../NES/fpganes/src/ppu.v) 的 256 字节主 OAM 仍由原来的存储器提供。二级 OAM 是每行 8 个槽、每槽 4 字节的临时表。原先 32×8 位用 256 个 FF 保存，另需写入译码和组合读选择。新实现单独占用一个 8 位 SDPB 的低 32 字节。两个存储器分别写入，CPU 写主 OAM 与评估器写二级 OAM 可以发生在同一个上升沿。

- 写端 A 沿用上升沿、`ce && !state[1]`、`sprtemp_ptr` 和 `oam_bus`，保留评估、清空和写优先级。
- 读端 B 在下降沿采样地址，关闭输出流水级。周期 256 到 319，每组依次读取行内 Y、图块、属性、X，余下四拍保持 X。下一个上升沿仍由原有逻辑采样，未增加整拍。两端口读写边沿间隔约 93.33 ns。
- 数据在下降沿后才保证对当前地址有效。读取 $2004 与精灵取数都要在随后上升沿采样。单元测试改在下降沿后、消费上升沿前检查相同的周期和期望字节。普通 Verilator 使用同边沿的数组模型，精灵流水线专项通过 `-UVERILATOR` 编入厂商 SDPB 模型。
- [混音器](../NES/fpganes/src/apu.v) 在 DMC 关闭时，第二个索引为 `3 × Triangle + 2 × Noise`，两个输入均为 0 到 15，最大值 75。原曲线按每组 16 项存为常量，最后一组仅用 12 项。混音输出仍为 16 位，和 Pulse 查表同拍寄存。完整版 DMC 仍保留原 SP 查表，若在此 4K 工程重新启用 DMC，需重新安排 RAM 预算。

## 综合和布线

综合层级取 `NES4K_syn_rsc.xml` 的累计值。整机取布线报告 `NES4K.rpt.txt`，Logic 等于 LUT 加 ALU，本轮 ROM16 为零。原版 3 SP、6 SDPB、1 pROMX9，最终 2 SP、7 SDPB、1 pROMX9。层级之间有连带映射变化，整机收益以布线为准。

| 方案 | 整机 Logic | LUT | ALU | FF | 空闲 CLS | 全局 setup / hold 违例端点 | HyperRAM 用户 Fmax MHz |
|---|---:|---:|---:|---:|---:|---:|---:|
| V3.1.22 | 4281 | 4056 | 225 | 2678 | 31 | 970 / 0 | 78.972 |
| A 自动推断 | 4258 | 4033 | 225 | 2686 | 21 | 962 / 0 | 76.410 |
| B 显式 SDPB、五选一 | 4205 | 3980 | 225 | 2437 | 38 | 972 / 0 | 75.826 |
| C 显式 SDPB、末行单选 | 4211 | 3986 | 225 | 2437 | 38 | 960 / 0 | 77.333 |

选用 C。与 B 相比，多用 6 个 Logic，空闲 CLS 一样，在本次布线中 75 MHz 用户域多出 1.507 MHz 余量。与 V3.1.22 相比，整机少 70 个 Logic（1.64%）和 241 个 FF（9.00%），空闲 Logic 327 → 397，空闲 CLS 31 → 38。BSRAM 仍占 10/10。综合层级如下，父项包含子项。

| 层级 | LUT 旧 → 新 | FF 旧 → 新 | BSRAM 旧 → 新 |
|---|---:|---:|---:|
| NES | 2263 → 2193 | 1282 → 1041 | 3 → 3 |
| PPU | 1004 → 845 | 814 → 558 | 1 → 2 |
| PPU / sprite_ram | 266 → 99 | 281 → 25 | 1 → 2 |
| APU | 531 → 655 | 289 → 304 | 1 → 0 |
| APU / lookup | 46 → 152 | 15 → 30 | 1 → 0 |

## 方案记录

A 用普通 76 项 case 描述混音表，并给二级 OAM 加 block 属性和下降沿读寄存器。Gowin 给混音表分配了 1 块 pROM，二级 OAM 仍占 256 个 FF，另增 8 个输出 FF。该写法没有实现预期的 RAM 调配。

B 显式例化 SDPB，将 TND 表拆成五行，用地址高三位选择一行。C 进一步用索引第 6 位单独选择末行，其他四行用第 5、4 位选择。两种写法均只要求在合法索引范围内等价。

## 时序

[SDC](../NES/fpganes_4k/src/NES4K_V1_0_120.sdc) 增加 6 条报告命令，未修改时钟或加入例外。表内为各组报告最差余量，单位 ns。

| 二级 OAM 端口 | setup | hold |
|---|---:|---:|
| 读地址 ADB | 88.962 | 94.241 |
| 写数据 DI | 83.096 | 2.020 |
| 读数据 DO | 47.919 | 13.993 |

DO 组最差 setup 为下降沿 DO[0] 到上升沿 APU 噪声长度计数器 D，关系 93.333 ns，数据延迟 44.410 ns。该静态组合路径经 CPU 总线，不能据此判断存在同拍读写操作。

| 时钟 | 目标 MHz | V3.1.22 Fmax MHz | V3.1.23 Fmax MHz |
|---|---:|---:|---:|
| NES / PPU | 5.357 | 7.144 | 7.413 |
| HyperRAM 用户 | 75 | 78.972 | 77.333 |
| HDMI 像素 | 25.2 | 60.330 | 50.557 |

三个域的域内 setup 和 hold 违例端点均为零。全局仍有 960 个 setup 违例端点，hold 为零。TCK 未约束、时钟关系及板载输入时钟普通布线告警仍在，整机时序未签核。

## 复现与验证

在本工作树根目录执行以下命令。

```powershell
$tests = '.\NES_TangNano4K\NES\fpganes_4k\tests'
powershell -ExecutionPolicy Bypass -File "$tests\run_ppu_sprite_pipeline_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_ppu_top_sprite_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_ppu_sprite0_reanchor_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_ppu_overflow_reanchor_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_rom_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_timer_regression_tb.ps1" -CompareBaseline
powershell -ExecutionPolicy Bypass -File "$tests\run_apu_dmc_trim_tb.ps1"
powershell -ExecutionPolicy Bypass -File "$tests\run_hdmi_ecp5_tb.ps1"
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

八项专项回归通过。PPU 覆盖厂商原语和数组模型、8 精灵评估/取图/绘制、第 9 个溢出、Sprite 0 命中和帧重对齐。混音表与参考值对照覆盖完整版 6293 组、四通道 2356 组。四通道与 DMC 关闭专项 35038 拍，APU 对照沿用脚本基准 `722e1be`，完成 1411798 拍，含每路 32768 组扫频输入及 8 次 IRQ 上升沿。HDMI 覆盖光栅、音频包、ACR、AVI、48 kHz 和 PCM 邮箱。第一轮日志在 `build/regression/`。选定 C 后重跑受影响的三项 APU 回归，日志在 `build/regression-C/`。保留高云原语库及 HDMI 测试中已有的位宽等告警。

原始 V3.1.22 报告位于同级工作树 `../nes322-pulse/build/Rfinal/`。本机本轮各组源码与报告见 `build/A/`、`build/B/`、`build/C/`，日志在 `build/A.log`、`build/B.log`、`build/C.log`。最终位流 `build/C/NES4K.fs` 与工程输出 SHA256 相同，为 `4C568DC498A7870A989853D92415E30CD013D21E9356E082FABA20DFF37FF8F2`。

本轮未运行全仓库回归。

## 2026-12-24 实板无头验证

在 `bea7866` 工作树核对上述位流哈希。Gowin Programmer 以 2.5 MHz 扫描到一颗 GW1NSR-4C（ID `0x0100981B`）。对 `build/C/NES4K.fs` 执行 SRAM Program and Verify，写入和读回均达到 100%，报告 `Verify success`。User Code `0x0000E675` 与位流一致，Status Code 为 `0x0003B020`。未写 Flash。

使用 `NES_TangNano4K/dist/V3.1.20/load_rom_user1.py` 在通道 0 加载与前版相同的 `pig.NES`，ROM SHA256 为 `56B50A3C7BED3F3E9BE61C8D330FA9733D948F3C39D735EE3BAABF064F77860E`。USER1 标称 TCK 1 MHz。USER2 在 HOLD、WRITE、READBACK、RESUME 四阶段依次为 `0x10`、`0x30`、`0x10`、`0x00`。18434 个 32 位字（73736 字节）全量回读一致，CPU 暂停解除。日志位于本机 `build/program_v3.1.23.log` 和 `build/pig_v3.1.23.log`。

本次未采集 HDMI 画面或音频。回读覆盖加载数据，无法直接判定游戏运行、二级 OAM 绘制、Sprite 0 分屏或混音效果。
