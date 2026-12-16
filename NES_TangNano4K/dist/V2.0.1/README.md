# Tang Nano 4K NES V2.0.1

本目录包含虚拟手柄功能对应的 FPGA 位流、PC 键盘手柄程序和 USER1 ROM 加载程序。

## 文件

- `NES4K_V2.0.1.fs`：Gowin GW1NSR-4C 位流。
- `virtual_controller.py`：键盘虚拟手柄。Z/X 对应 A/B，空格对应 Select，Enter 对应 Start，方向键控制方向。
- `load_rom_user1.py`：通过板载 FTDI/JTAG USER1 加载并回读校验 ROM 数据。
- `tangnano4k_d2xx_user1_scan.py`、`tangnano4k_gpio_jtag_loopback.py`：ROM 加载程序依赖的 D2XX/JTAG 模块，请与加载脚本放在同一目录。

## 使用

先用 Gowin Programmer 对 `NES4K_V2.0.1.fs` 执行 **SRAM Program and Verify**（operation index 4）。不要选择 Flash 操作。

ROM 加载程序的输入是按本工程 USER1 布局准备好的 `.bin` 载荷，例如 `mario.payload.bin` 或 `pig.payload.bin`；标准 `.NES` 文件不能直接作为输入。加载示例：

```powershell
py -3 .\load_rom_user1.py D:\path\to\mario.payload.bin --channel 0
```

开始键盘控制：

```powershell
py -3 .\virtual_controller.py --channel 0
```

虚拟手柄窗口需要保持焦点。状态只在按键变化时发送；失焦和正常关闭时发送全松开。ROM 加载和虚拟手柄共用 FTDI/JTAG 通道，切换游戏时先关闭虚拟手柄窗口，完成 ROM 加载后再启动。

两种工具需要 Windows Python（含 Tkinter）及 Gowin Programmer 提供的 `ftd2xx.dll`；默认 DLL 路径在 Gowin Programmer V1.9.11.03 Education 安装目录。可用 `--ftd2xx` 指定其他 DLL。

## 验证记录

- 2026-12-15：Gowin Programmer SRAM Program and Verify 成功，User Code `0x0000C5CA`；Flash 未写入。
- `pig.NES`、`mario.NES` 对应的 USER1 载荷均通过 18,434 字全量回读。
- 用户确认 `pig.NES` 上的虚拟手柄测试正常。Mario 载荷已加载并回读通过，尚未收到 Mario 游戏画面的实测反馈。
- SHA256 和具体加载日志见工程根目录的 `BUILD_VERIFICATION.md`。
- STA 未完成时序签核；详见 `BUILD_VERIFICATION.md`。
