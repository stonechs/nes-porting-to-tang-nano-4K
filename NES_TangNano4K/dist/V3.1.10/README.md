# Tang Nano 4K NES V3.1.10

交付件包含位流、Gowin 工程、工程引用的 RTL 和约束，以及 ROM 加载和虚拟手柄脚本。

## 下载与使用

用 Gowin Programmer 将 `NES4K_V3.1.10.fs` 写入易失 SRAM。随后在本目录执行

```powershell
py -3 .\load_rom_user1.py D:\path\to\game.nes --channel 0
py -3 .\virtual_controller.py --channel 0
```

方向键控制移动，Z/X 对应 A/B，Enter/空格对应 Start/Select。加载器支持 Mapper 0 iNES，加载后进行全量回读。

## Gowin 工程

打开 `NES4K_V3_1_10.gprj`。请保留同目录下的 `gowin_project` 文件夹，其中包含工程引用的源码和约束。命令行构建时，在本目录执行

```powershell
& 'C:\Gowin\Gowin_V1.9.11.03_Education_x64\IDE\bin\gw_sh.exe' .\build.tcl
```

使用 Gowin EDA V1.9.11.03 Education。交付位流 SHA256 为 `7FBD5825A3B47096C5A209A9FEF957685525F50BD31509F95192AE1D6F65A0F7`。

本版精简 USER2 状态扫描。全量仿真及 Gowin 构建通过，时序尚未签核，V3.1.10 尚未上板验证。
