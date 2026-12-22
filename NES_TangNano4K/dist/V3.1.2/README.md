# Tang Nano 4K NES V3.1.2

HDMI 音频版，保留双 Pulse、Triangle 和 Noise，DMC 已裁剪。

修正 PPU 生成时钟相位约束、帧重锚时的精灵溢出清除和 CHR-ROM 写保护。HyperRAM 延迟、Simple2x 行调度及其余 APU 边界行为保持原状。长度计数器非零时同拍递减优先，保留现有实现。

专项仿真和 Gowin 构建通过。全局仍有 681 个 setup、2 个 hold 违例端点，尚未完成时序签核和实板验证。

位流 SHA256 `46EF9649B02F8670BBD0823212DA1060CD29AAB2E6D395B5D709B7EABAC66F00`。

使用 Gowin Programmer 将位流写入易失 SRAM。加载 ROM 和启动虚拟手柄的方法见项目 README。
