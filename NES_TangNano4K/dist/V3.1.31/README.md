# Tang Nano 4K NES V3.1.31

支持 HDMI 画面、四通道音频及虚拟手柄，DMC 关闭。CPU 微码 L+A+B 联合 LUT 使用可达状态 don't-care 优化。相较 V3.1.30，Logic 2813 → 2972，BSRAM 10 → 9。

## 下载与运行

使用 Gowin Programmer 对 NES4K_V3.1.31.fs 执行 SRAM Program and Verify。该位流使用易失 SRAM。

在本目录执行

```powershell
py -3 .\load_rom_user1.py D:\path\game.nes --channel 0
py -3 .\virtual_controller.py --channel 0
```

加载器支持 Mapper 0 iNES 并全量回读。方向键移动，Z/X 对应 A/B，Enter 对应 Start，空格对应 Select。加载 ROM 前关闭手柄窗口。

## 工程与验证

解压 Gowin_project_V3.1.31.zip，打开 NES_TangNano4K/NES/fpganes_4k/fpganes_4k.gprj。使用 Gowin EDA V1.9.11.03 Education。

完整回归及 Gowin 构建通过。发布位流已通过 SRAM 校验，Mario 全量回读一致，采集观察到画面变化。音频、手柄和长期稳定性尚未单独验证。主线重建位流与发布位流仅生成时间不同。
