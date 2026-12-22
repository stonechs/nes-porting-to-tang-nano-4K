# Tang Nano 4K NES V3.0.4

默认裁剪 DMC，保留双 Pulse、Triangle、Noise 和 HDMI-a。DMC 采样音效缺失，OAM DMA 保留。视频 640×480 / 60 Hz，音频 48 kHz / 16 bit。

## 加载

使用 Gowin Programmer 将 `NES4K_V3.0.4.fs` 写入易失 SRAM 并校验。加载 ROM 和运行虚拟手柄

    py -3 .\load_rom_user1.py D:\path\to\pig.nes --channel 0
    py -3 .\virtual_controller.py --channel 0

## 构建与时序

- Gowin V1.9.11.03 Education 综合、布局布线和位流生成通过。
- 逻辑 4419/4608，较 V3.0.3 减少 122。寄存器 2824，减少 90。BSRAM 10/10。
- 同域 Fmax 为 PHY 81.832 MHz、system 47.065 MHz、像素 50.129 MHz、PPU 6.106 MHz。
- 全局 852 个 setup、2 个 hold 违例，时序尚未签核。
- 未进行实板音视频验证，未写 Flash。

SHA256 `FE605A505DCF3A868FFE8665E7BECF0C94D0A047E0F081FC507F5553AAED362D`

[裁剪说明](../../docs/dmc_trim_v3.0.4.md)
