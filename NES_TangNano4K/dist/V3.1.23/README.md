# Tang Nano 4K NES V3.1.23

有声版本，保留四通道 APU。二级 OAM 使用独立 BSRAM，四通道混音表改用逻辑查表。

## 文件与使用

- `NES4K_V3.1.23.fs` 是实板验收位流。使用 Gowin Programmer，选择 SRAM Program and Verify。
- `Gowin_project_V3.1.23.zip` 包含 RTL、约束和 Gowin 工程。解压后打开 `NES_TangNano4K/NES/fpganes_4k/fpganes_4k.gprj`。命令行构建可从解压根目录进入 `NES_TangNano4K`，运行 Gowin 的 `gw_sh NES/fpganes_4k/run_all.tcl`。
- `load_rom_user1.py` 用于加载 Mapper 0 的 iNES 文件，支持 16/32 KiB PRG 和 0/8 KiB CHR。请自行提供 ROM。
- `virtual_controller.py` 打开虚拟手柄。方向键移动，Z、X 为动作键，Enter 为 Start，空格为 Select。

在本目录运行

```powershell
py -3 .\load_rom_user1.py D:\path\to\game.nes --channel 0
py -3 .\virtual_controller.py
```

加载前关闭手柄窗口以释放 JTAG。Python 工具默认使用 Gowin 安装目录中的 ftd2xx.dll。

## 验证

Gowin SRAM Program and Verify 通过。Pig 全量回读 18434 个 32 位字一致，用户确认实板运行正常。未写 Flash。

布线 Logic 4211/4608，FF 2437，BSRAM 10/10。全局仍有 960 个 setup、0 个 hold 违例端点，整机时序尚未签核。

详细设计与回归见仓库 docs/ppu_oam_area_v3.1.23.md。
