# Tang Nano 4K NES V3.1.28 有声版

整机布线 Logic 从 V3.1.27 的 3789 降至 3142/4608，减少 17.08%。使用专用 32 位 HyperRAM 控制器，物理 CK 为 75 MHz。保留 CPU、PPU、四通道音频、HDMI 和虚拟手柄。DMC 关闭。

## 下载与运行

使用 Gowin Programmer 对 `NES4K_V3.1.28.fs` 执行 SRAM Program and Verify。该操作使用易失 SRAM。

在本目录执行以下命令，或在仓库根目录加上对应的目录前缀。

```powershell
py -3 .\load_rom_user1.py D:\path\game.nes --channel 0
py -3 .\virtual_controller.py --channel 0
```

加载器支持 Mapper 0 iNES，自动转换并全量回读。方向键移动，Z/X 对应 A/B，Enter 对应 Start，空格对应 Select。加载 ROM 前关闭手柄窗口以释放 JTAG。

## 工程

解压 `Gowin_project_V3.1.28.zip`，打开 `NES_TangNano4K/NES/fpganes_4k/fpganes_4k.gprj`。Gowin EDA V1.9.11.03 Education 可执行仓库中的 build.ps1。

## 验证

21 组既有回归和两项新仿真通过。实板 SRAM 校验通过，两轮 64 KiB 互补 PRG 数据回读零错误，Pig 和 Mario 载荷全量回读一致。用户确认 Mario 运行成功。全局 STA 仍有 325 个 setup、0 个 hold 违例端点。温度、电压和长期采样裕量尚未验证。

详见 [设计与验证记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.28/NES_TangNano4K/docs/compact_hyperram_v3.1.28.md)。
