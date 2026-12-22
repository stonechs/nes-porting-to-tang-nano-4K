# Tang Nano 4K NES V3.0.5

本版本归档实板测试结果。RTL 和位流沿用 V3.0.4，未修正已发现的 APU 计时问题。位流 SHA256 为 FE605A505DCF3A868FFE8665E7BECF0C94D0A047E0F081FC507F5553AAED362D。

## 加载

使用 Gowin Programmer 对 NES4K_V3.0.5.fs 执行 SRAM Program and Verify。然后从本目录运行

    py -3 .\load_rom_user1.py D:\path\to\game.nes --channel 0
    py -3 .\virtual_controller.py --channel 0

加载器支持 Mapper 0 iNES。使用手柄时方向键控制移动，Z/X 对应 A/B，Enter 对应 Start，空格对应 Select。

## 实板结果

- V3.0.4 发布位流写入 SRAM 并校验成功。此次 V3.0.5 使用相同位流，未写 Flash。
- Balloon 的 PRG/CHR 全量回读通过。用户确认画面和声音正常。
- Mario 的 PRG/CHR 全量回读通过。用户观察到有画面，但无法启动游戏。原因尚未定位，手柄响应和游戏运行状态仍需进一步验证。
- 测试 ROM 的 HDMI 音频采集确认 Pulse 计时偏差及 t=32 静音。Triangle 频率符合参考。Noise 有输出，内部移位间隔尚未实测。

## 构建与限制

Gowin 构建结果沿用 V3.0.4。逻辑 4419/4608，寄存器 2824，BSRAM 10/10。全局 852 个 setup、2 个 hold 违例，时序尚未签核。此版本未重新综合。
