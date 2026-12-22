# Tang Nano 4K NES V3.1.1

修正双脉冲定时器周期、噪声移位间隔和脉冲频率有效范围。

- Pulse 64/128 分别每 130/258 个 CPU 周期步进，噪声索引 0 每 4 周期步进。
- 定时器 8 可输出，7 静音。保留扫频目标溢出静音。
- Gowin 构建成功，逻辑 4454/4608，BSRAM 10/10。时序未签核，尚未实板验证。
- SHA256: 7990CC6B443509CD6445BB0C71167EC48D175E28801454A769BEA9E756B971C1

从本目录运行

    py -3 .\load_rom_user1.py D:\path\to\game.nes --channel 0
    py -3 .\virtual_controller.py --channel 0
