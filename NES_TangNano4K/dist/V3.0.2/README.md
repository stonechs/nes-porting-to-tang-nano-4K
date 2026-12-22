# Tang Nano 4K NES V3.0.2

DVI 输出 640×480，60 Hz。像素时钟 25.2 MHz，TMDS 串行时钟 126 MHz。NES 和 HyperRAM 时钟保持不变。

## 加载

使用 Gowin Programmer 将 NES4K_V3.0.2.fs 写入易失 SRAM 并校验。加载 ROM 和运行虚拟手柄

    py -3 .\load_rom_user1.py D:\path\to\pig.nes --channel 0
    py -3 .\virtual_controller.py --channel 0

## 验证

- 2026-12-21 完整 test.ps1 通过，包含 640 列映射、光栅同步和 PPU 帧重同步联合仿真。
- Gowin 综合、布局布线和位流生成成功。逻辑 3598/4608，寄存器 2338，BSRAM 9/10。
- PHY Fmax 79.585 MHz，system 62.079 MHz，像素域 41.039 MHz。
- 全局 483 个 setup、1 个 hold 违例端点，时序尚未签核。跨域关系仍有警告。
- 尚未上板验证显示和手柄。未写 Flash。
- SHA256 3E94E6C534282C4E94D39B0BAF8BC33D4A11664DA676CADF9A68E185D4C83FE5
