# Tang Nano 4K NES V3.1.20

高云 HyperRAM 有声版。NROM 由 USER1 整字写入 PRG，读数据与 ACK 同拍返回，保留 16 个用户时钟的最小命令间隔、Burst16 目标字选择、CPU 字缓存及 DMA 门控。

- 位流为 `NES4K_V3.1.20.fs`，SHA256 为 `E05C3D673FD6D32AD3163E8410813DCCA422D565554C8E626CA083AD233CD3F3`。
- 向 GW1NSR-4C 下载位流时选 SRAM Program and Verify。
- 在本目录执行 `py -3 load_rom_user1.py D:\path\to\game.nes --channel 0` 加载 Mapper 0 ROM。ROM 文件需自行提供。
- 下载完成后执行 `py -3 virtual_controller.py`。方向键控制移动，Z、X 对应两个动作键，Enter 开始，空格选择。再次下载前请关闭手柄窗口以释放 JTAG。
- 实板 SRAM 校验与三轮 CPU 读取 PRG、经 PPU 写入 CHR 的回读测试通过。Pig 已完成全量下载校验，游戏画面和声音待现场确认。
- 布线后 Logic 4497/4608，BSRAM 10/10，仍有 967 个 setup 违例端点和 0 个 hold 违例端点。时序未签核。

[改动和验证记录](../../docs/hyperram_v3.1.20.md)
