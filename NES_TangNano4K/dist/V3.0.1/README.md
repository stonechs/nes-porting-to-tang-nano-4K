# Tang Nano 4K NES V3.0.1

`acpu` 分支的 LiteX HyperRAM 全系统版本。

## 配置

- PHY 75 MHz，系统 37.5 MHz，HyperRAM CK 18.75 MHz。
- PPU 5.357143 MHz，CPU 有效节拍约 1.785714 MHz。
- LiteX 2:1，关闭 burst，固定模式，读 latency=3、写 latency=7。器件配置寄存器未改写。
- USER1 使用 32-bit PRG 传输。CHR、CPU 工作 RAM 和实体按键使用 PPU 时钟。

## 加载与运行

通过 Gowin Programmer 对 `NES4K_V3.0.1.fs` 执行 SRAM Program and Verify，随后关闭虚拟手柄并运行

```powershell
py -3 .\load_rom_user1.py D:\path\to\pig.nes --channel 0
py -3 .\virtual_controller.py --channel 0
```

加载器支持 Mapper 0 iNES 和准备好的 .bin，写入后全量回读。虚拟手柄方向键对应方向，Z/X 对应 A/B，空格/Enter 对应 Select/Start。

## 验证与限制

- 2026-12-21 全量仿真和 Balloon JTAG 联合仿真通过。
- 全系统 SRAM Program and Verify 成功。Balloon、Pig 各 18,434 个字回读匹配，CPU 已解除运行保持。HDMI 画面和手柄表现尚未确认。
- Gowin 布线资源 Logic 3588/4608、寄存器 2329、BSRAM 9/10。PHY Fmax 81.063 MHz，system Fmax 57.186 MHz。
- 全局仍有 474 个 setup、0 个 hold 违例，时序尚未签核。数字仿真未覆盖模拟 IO 和刷新。
- 位流 SHA256 为 `A57187393606D671BB717F9206E6E655ACE97D501AFF20DAD272E06CDDA53576`。
