# Tang Nano 4K NES V3.0.0

LiteX HyperRAM 实验线，分支 `acpu`。

## 配置

- PHY 75 MHz，系统 37.5 MHz，HyperRAM CK 18.75 MHz。
- PPU 5.357143 MHz，CPU 有效节拍约 1.785714 MHz。
- LiteX 2:1、非突发、固定 latency=3。
- USER1、CHR、CPU 工作 RAM 和实体按键使用 PPU 时钟。

## 下载与运行

先用 Gowin Programmer 对 `NES4K_V3.0.0.fs` 执行 SRAM Program and Verify，不写 Flash。随后运行

```powershell
py -3 .\load_rom_user1.py D:\path\to\mario.nes --channel 0
py -3 .\virtual_controller.py --channel 0
```

加载器支持 Mapper 0。加载时关闭虚拟手柄。V3 加载器包含低频 USER1 扫描回读位序修正。

## 验证与限制

- 2026-12-21，SRAM Program and Verify 成功。Mario 的 18,434 个字全量回读匹配，随后解除运行保持。
- 本次尚未确认 HDMI 画面和手柄表现。
- 布线资源为 Logic 3594/4608、CLS 2182/2304、BSRAM 9/10、PLL 2/2。
- 存在跨时钟 setup 违例和未约束 TCK 警告，时序尚未签核。
- 位流 SHA256 为 `3DEE5AD7C4B08C3CA0674482A293DD481A412753A6CDB7DA68C3D4922FB43378`。
