# V3.1.14 APU 关闭诊断

基于 V3.1.13，为排查 Gowin HyperRAM 合入后的黑屏问题，启用 `NES_4K_NO_APU`。NES 核心不例化 APU，音频、APU IRQ、DMC DMA 请求置零。CPU 的手柄和 PPU 寄存器译码保留。HDMI 视频链路保留，PCM 输出静音。恢复声音时取消该宏。

## Mapper 变化

V3.1.13 之前，4K 顶层强制 Mapper 0，但 MultiMapper 的编号 0 选择 Mapper28 的 NROM 模式。V3.1.13 将 4K 专用通路改为直接例化 MMC0，保留 CPU 2 KiB 工作 RAM 和名称表路由。16 KiB PRG 镜像通过屏蔽 A14 实现，32 KiB 保留 A14。直接 MMC0 不再有 Mapper28 的模式和银行寄存器写入副作用。通用 NES 默认仍使用 MultiMapper。

## 验证

- Gowin 综合、布局布线、位流生成成功，逻辑 3681/4608，BSRAM 9/10。
- FPGA SRAM Program and Verify 成功，未写 Flash。Balloon USER1 全量回读 18434 个 32 位字一致，CPU 恢复。
- 视频是否恢复须由显示器观察确认。ROM 回读无法证明 CPU 实际执行或画面正常。
- 时序仍有时钟关系警告，未完成时序签核。

位流位于 `build/gowin_no_apu_3114_20261223/NES/fpganes_4k/impl/pnr/fpganes_4k.fs`，SHA256 为 `E402206337B485D6BD22A51BE8CB005B7C02ED775D4E5B15D4BA045E62CF57CB`。
