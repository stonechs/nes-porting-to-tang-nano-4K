# Tang Nano 4K NES V2

本目录是独立的 Tang Nano 4K V2 工程，版本对应 V1.0.120。仓库根目录原有的 Tang Nano 9K 工程继续保留。

## 从仓库根目录构建

在 `D:\2026work\hi631nes` 下执行

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

默认使用 Gowin EDA V1.9.11.03 Education。其他安装位置可传入 `-GowinShell <gw_sh.exe 路径>`。工程文件为 `NES/fpganes_4k/fpganes_4k.gprj`，生成的位流位于 `NES/fpganes_4k/impl/pnr/NES4K.fs`。以上路径相对于本目录。

经过实板验证的原始发布位流保存在 `dist/V2/NES4K_V2.fs`，重新构建不会覆盖它。

## 专项回归

从仓库根目录执行

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

覆盖名称表下降沿访问、PPUDATA、CHR/JTAG 写入窗口和 HyperRAM 控制器。需要 OSS CAD Suite Verilator、Visual Studio C++ Build Tools，部分脚本还需要 Python。更多测试脚本位于 `NES/fpganes_4k/tests`。

## 版本与验证

名称表 BSRAM 使用 PPU 下降沿访问，PPU 在上升沿取数。V2 的 Mario、pig、balloon 实板记录和发布限制见 `dist/V2/RELEASE.md`。本仓库重新构建的结果见 `BUILD_VERIFICATION.md`。
