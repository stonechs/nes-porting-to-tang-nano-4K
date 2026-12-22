# Tang Nano 4K NES V3.0.6

修正 HDMI 帧重锚时 Sprite 0 命中标志未清零的问题。Mario 的 NMI 程序此前可能一直等待该标志清除。

- Sprite 0 专项测试通过，带帧重锚的 Mario 对照仿真通过。
- Gowin 构建和 SRAM Program and Verify 成功。Mario ROM 全量回读通过。
- 实际游戏启动与画面由用户进一步验证。
- SHA256: 87A2E6B5E4FCAE32E0E4EA28D8218CEAD54DE07F29BAEAD48C777274E15A6301

从本目录运行

    py -3 .\load_rom_user1.py D:\path\to\mario.nes --channel 0
    py -3 .\virtual_controller.py --channel 0

Enter 为 Start，空格为 Select，Z/X 为 A/B。位流仅写入 SRAM，未写 Flash。
