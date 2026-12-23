# V3.1.19

修复 NROM 启动时 PRG 读取请求未正确发出的问题，保留四声道 APU 和 PRG 缓存。

- 位流 `NES4K_V3.1.19.fs`
- SHA256 `4892ABFB429EB08CA38C243ABBF3BCE225E1ED88D0DD99F5B01010376720063C`
- 加载 ROM `python load_rom_user1.py game.nes`
- 虚拟手柄 `python virtual_controller.py`

最终位流已写入易失 SRAM 并校验，Pig 全量回读匹配。此前测试位流通过 CPU 经 HyperRAM 取指、PPU 写入 CHR 的板上测试，用户确认测试集 Mario 有画面、原 `mario.NES` 重载后有声音，Pig 正常。时序尚未签核。
