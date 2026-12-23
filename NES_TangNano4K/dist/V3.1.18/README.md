# V3.1.18

保留四声道 APU，HyperRAM 适配层在数据寄存后一个用户时钟周期发布 ACK。

- 位流 `NES4K_V3.1.18.fs`
- SHA256 `4E86B83FF13EF3147CF7C81C82DA2AA77C2191D9F3A2F6799A90FCF2654D8C5D`
- 加载 ROM `python load_rom_user1.py game.nes`
- 虚拟手柄 `python virtual_controller.py`

SRAM 校验及 Balloon 全量回读通过。画面和声音待现场确认。时序尚未签核。
