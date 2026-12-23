# V3.1.17

恢复 Pulse 1、Pulse 2、Triangle、Noise 四声道 APU，DMC 保持关闭。4K 顶层按 USER1 加载器支持的 NROM 容量约束映射标志。

- 位流：`NES4K_V3.1.17.fs`
- SHA256：`944266484A016D168BF157F6657E31BF9315AB28399FCF13C02A5F916A0EAEE7`
- ROM 加载：`python load_rom_user1.py game.nes`
- 虚拟手柄：`python virtual_controller.py`

Gowin 布线完成，Logic 4592/4608，BSRAM 10/10。时序尚未签核。SRAM 写入校验和 Balloon ROM 全量回读通过。画面和声音待现场确认。
