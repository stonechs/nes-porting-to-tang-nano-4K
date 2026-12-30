# V3.1.20 · NROM HyperRAM 适配层

2026-12-23，基于 V3.1.19（f600691）。沿用高云 IP、150 MHz 物理时钟、75 MHz 用户时钟、Burst16 和原有 SDC，保留四声道 APU、HDMI、CPU 字缓存、DMA 门控和 JTAG 虚拟手柄。

## 协议变化

- A 和 B。4K 顶层启用 NES4KMemoryController 的 NROM_PRG 参数，USER1 是唯一的外部 PRG 写入源。32 位写数据直接来自加载器，目标字四个字节均写入，其余三拍继续屏蔽。CPU 工作 RAM 和 CHR 的写通路保持不变。通用控制器默认保留字节写。将来增加可写卡带 RAM 时还需扩展 NES 请求译码和顶层仲裁。
- C。command_gap 由 5 位改为 4 位。发命令时装入 15，减至 0 后才允许下次发命令，最小间隔保持 16 个用户时钟。
- 取消 ack_ready。目标读字和 ACK 在同一用户时钟沿寄存。写 ACK 在第 4 拍产生。REQ 撤销且整个突发结束后才清除 ACK。响应指示提前 13.33 ns，能否提前推进 CPU 取决于采样相位。CPU 和 DMA 仍必须等待有效应答。

## 测试与复现

在 NES_TangNano4K 目录运行。以下命令只进行仿真与构建。

```powershell
foreach ($name in 'gowin_hyperram_word', 'nrom_loader_word', 'nes4k_hyperram_dma_integration', 'nrom_prg_start', 'hyperram_prg_cache', 'hyperram_oam_dma', 'hyperram_burst16', 'nes4k_req_source_handoff', 'nes4k_jtag_prg_word') {
    & ".\tests\run_${name}_tb.ps1"
    if ($LASTEXITCODE -ne 0) { throw $name }
}
.\build.ps1
```

仿真以高云 IP 用户接口行为模型代替物理 DDR。桥测试独立计数有效拍，检查 ACK 既不提前也不滞后。加载器测试覆盖两个 16 字节块、四个字位置、逐字节读取和误写保护。DMA 集成按 150 MHz 物理时钟运行，明确禁止 CPU/DMA 向外部 PRG 发起写请求，读请求不检查无效的写数据。

[历史板测脚本](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.40/NES_TangNano4K/diagnostics/gowin_hyperram_cpu/nrom_prg_to_chr.py) 会替换当前游戏。它生成新的 32 KiB NROM，加载后先回读全部 18434 个字，再运行 CPU。CPU 执行 256 次分散的 PRG 绝对地址读取，经 $2007 写入起初全零的 CHR RAM，脚本通过 USER1 读取并逐字节比对。测试结束后需重新加载游戏。该脚本不编程 FPGA 或 Flash。

## 实测结果

Gowin EDA V1.9.11.03 Education，GW1NSR-LV4CQN48PC6/I5。V3.1.19 对照组取自与已发布位流 SHA256 一致的构建，V3.1.20 取自本次 build.ps1，均启用四声道 APU 和 HDMI。未更改约束或加入时序例外。

| 指标 | V3.1.19 | V3.1.20 |
|---|---:|---:|
| 综合 memory LUT / 寄存器 | 975 / 789 | 930 / 781 |
| 综合 memory 自身 LUT | 131 | 95 |
| 综合 gowin_bridge 含 IP 的 LUT / 寄存器 | 844 / 786 | 835 / 778 |
| 综合 nes 含子模块的寄存器 | 1276 | 1267 |
| 综合四声道 APU LUT / 寄存器 | 551 / 274 | 555 / 274 |
| 整机布线后 Logic / 4608 | 4543 | 4497 |
| 整机布线后 LUT / ALU | 4303 / 240 | 4257 / 240 |
| 整机布线后 FF | 2734 | 2717 |
| CLS / 2304 | 2299 | 2297 |
| BSRAM / 10 | 10 | 10 |
| 用户域 Fmax（MHz） | 75.039 | 75.561 |
| PPU 域 Fmax（MHz） | 6.427 | 6.614 |
| 像素域 Fmax（MHz） | 38.789 | 41.183 |
| 全局 setup / hold 违例端点 | 1010 / 0 | 967 / 0 |

整机节省 46 Logic 和 17 FF，余量 111 Logic、7 CLS、0 BSRAM。memory 层次的 45 LUT 减量中，外围少 36 LUT，包含 IP 的桥少 9 LUT。层次综合与整机布线的统计口径不同。先前只做 A 的实验结果为 4426 Logic，合并版多占 71 Logic，不能将各组收益简单相加。

75 MHz 用户域内部报告 0 个 setup 和 hold 违例。全局最差 setup 从 memory/gowin_bridge/rword_24_s0/Q 到 nes/gen_apu.apu/Sq1/LenCtr_1_s0/D，要求关系 13.333 ns，数据延迟 47.079 ns，slack 为 −33.388 ns。仍有跨域时序和时钟关系警告，未完成时序签核。行为模型与实板自测不能证明所有工作条件下均满足建立和保持时间。

### 功能回归

上述 9 项专项仿真全部通过，包括 Gowin 同拍 ACK、NROM 整字加载、4K DMA 集成、NROM 启动、PRG 字节路由、可变应答延迟 OAM DMA、Burst16 边界、请求源交接及 JTAG PRG 整字访问。未运行完整 test.ps1。原始日志位于本机构建目录 build/v3120。

- 4K DMA 集成仿真通过在途复位恢复。重启后接收 1099 次请求，DMA 读 64 个字，完成 256 次 OAM 写入和 256 次 CPU 回读。按请求捕获与 ACK 的仿真时间戳，四个字位置分别等待约 160、173、187、200 ns。完成的 CPU/DMA 事务没有错过首次取数机会。此结果依赖模型读延迟，未测量物理器件的 ACK 延迟。
- 目标板 GW1NSR-4C，ID 0x0100981B。首次 SRAM Program 完成后，又用 SRAM Program and Verify 写入相同位流并读回校验成功。未写 Flash。
- 使用 3 组不同 PRG 数据，每轮 USER1 下载并回读 18434 个 32 位字，CPU 取指后读取 256 个分散地址并经 PPU 写入 CHR。JTAG 共比对 768 字节，全部匹配。三轮数据前 8 字节分别为 4e66404a73b8dad6、c8502933e2a3ce9a、455e6eee9d7f2443。
- 最后加载本机 pig.NES，先 HOLD，再写入和逐字回读，18434 个字全部匹配，RESUME 后 USER2 为 0x00。虚拟手柄窗口已恢复。未直接观察本次游戏画面和声音。
