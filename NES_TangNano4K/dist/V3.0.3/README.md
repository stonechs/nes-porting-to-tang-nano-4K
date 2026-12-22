# Tang Nano 4K NES V3.0.3

HDMIAudio ECP5 派生 HDMI-a 输出，640×480、60 Hz，48 kHz / 16 bit 双声道输出 NES 单声道 PCM。像素时钟 25.2 MHz，串行时钟 126 MHz。NES 和 HyperRAM 时钟保持原配置。

## 加载

使用 Gowin Programmer 将 `NES4K_V3.0.3.fs` 写入易失 SRAM 并校验。加载 ROM 和运行虚拟手柄

    py -3 .\load_rom_user1.py D:\path\to\pig.nes --channel 0
    py -3 .\virtual_controller.py --channel 0

## 构建与时序

- Gowin V1.9.11.03 Education 综合、布局布线和位流生成通过。
- 逻辑 4541/4608，寄存器 2914，BSRAM 10/10。
- 同域 Fmax 见报告，HyperRAM PHY 82.589 MHz，像素域 44.515 MHz，system 52.749 MHz，PPU 6.765 MHz。
- 全局 951 个 setup、0 个 hold 违例端点，时序尚未签核。跨域关系仍有警告。
- HDMI 显示和音频尚未实板验证，未写 Flash。

SHA256 `73ACEF3A49E0B7BF934341D20C1299679FB5909F0053D1EBD6C24C01707C10B1`

设计说明见 [HDMI-a 接入文档](../../docs/hdmi_ecp5_v3.0.3.md)。
