# Tang Nano 4K NES V3.1

主线版本采用 V3.0.6 的 Sprite 0 帧重锚修复。HDMI 帧同步时清除 PPU Sprite 0 命中标志，避免 Mario 等待标志清零时卡住。

- 位流与 V3.0.6 完全相同。
- Sprite 0 专项、Mario 帧同步对照仿真和完整 4K 回归通过。
- Gowin 综合、布局布线和位流生成成功。时序尚未签核。
- SRAM Program and Verify 及 Mario、Balloon ROM 全量回读通过。实际游戏运行效果需结合实板观察。
- SHA256: 87A2E6B5E4FCAE32E0E4EA28D8218CEAD54DE07F29BAEAD48C777274E15A6301

从本目录运行

    py -3 .\load_rom_user1.py D:\path\to\game.nes --channel 0
    py -3 .\virtual_controller.py --channel 0

Enter 为 Start，空格为 Select，Z/X 为 A/B。位流仅写入 SRAM，未写 Flash。
