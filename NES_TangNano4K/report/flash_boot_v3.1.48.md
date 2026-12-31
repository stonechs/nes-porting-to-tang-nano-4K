# V3.1.48 · 板载按键复位返回游戏菜单

2026-12-30，基线 [V3.1.47](flash_boot_v3.1.47.md)（`84a8113`）。[操作说明](../docs/flash_boot.md)

## 接线和复位范围

按 [Sipeed 引脚图](https://raw.githubusercontent.com/sipeed/sipeed_wiki/main/docs/hardware/zh/tang/Tang-Nano/assets/Tang_nano_4K_0813.jpg) 的朝向，元件面朝上，USB-C 在上，左侧靠 Sipeed 标志的按键是 USR_KEY_2。[CST](../NES/fpganes_4k/src/NES_TN4K_V1_0_120.cst) 和最终管脚报告均为 `menu_key_n`，15 脚，Bank 3，IOB5A，LVCMOS18，内部上拉，按下为低。右键没有接入。

- [顶层](../NES/fpganes/src/NES_TN4K.v)复用跨到 PPU 域的 HDMI 帧脉冲。[启动控制器](../NES/fpganes/src/NES4KFlashBoot.v)用两级寄存器同步输入，另用两位保存前一次采样和是否允许触发。连续两个帧脉冲采到按下时触发一次，约需 17～33 ms。连续两帧松开后才接受下一次。
- 复位复用 `cart_restart`。本次 CPU 重启会撤销卡带有效标记、设置 `0x40000000` 并恢复启动 ROM 映射。6502 重新从 `$FFFC` 取复位向量，忽略游戏留在 `$02` 的旧槽号，扫描 Flash 并选中默认游戏。PLL、HDMI、HyperRAM 控制器及 JTAG 接口继续工作。游戏进度不保留。
- 读取菜单、复制游戏、执行服务程序、擦除游戏和主机 HOLD 时，按键不会触发或预约复位。[菜单程序](../tools/flash/menu.inc)在宣布菜单可交互前采样手柄，避免已按住的 Start 或 X 被识别为新按键。

## 构建和布线

使用 ca65 / ld65 更新启动 ROM，Gowin EDA V1.9.11.03 Education 运行 `build.ps1` 通过。`build/V3.1.48/impl/pnr/NES4K.fs` 的 SHA256 为 `92A5AA2A3E1B7D6B8C7D6129730C0D65375D4ECF62A5332756D270A7E278DCD6`。

| 指标 | V3.1.47 | V3.1.48 | 变化 |
| --- | ---: | ---: | ---: |
| 启动 ROM 已用字节，含向量 | 1,873 | 1,876 | +3 |
| Logic | 3,021 | 3,010 | −11 |
| FF | 1,758 | 1,762 | +4 |
| CLS | 2,012 | 2,023 | +11 |
| BSRAM | 10 | 10 | 0 |
| STA setup / hold 违例端点 | 348 / 0 | 323 / 0 | −25 / 0 |

以上为两次整机构建差异。PPU 域报告 Fmax 为 9.550 MHz，HyperRAM 用户域为 75.935 MHz，像素域为 50.995 MHz。全局 STA 尚未签核。

## 验证

- `tests/run_flash_tb.ps1` 完整通过。仿真让 6502 从槽 63 启动并到达 `$C123`，模拟按键后检查复位、菜单字库、默认光标及卡带状态。另测 JTAG 直载后按键回空菜单。测试台缩短帧脉冲间隔，保留两级按键同步和连续两次采样。覆盖单帧抖动、长按、Start 未松开、加载中按键、主机 HOLD，以及删除期间按键。原服务读写和两组删除回归通过。
- Python 3.12 的 `tools/tests` 26 项和 `tests` 6 项均通过。
- 实板只执行 SRAM Program and Verify，User Code `0x00001DBF`，校验成功。采集卡显示菜单列出 7 个游戏，经虚拟手柄选择第 3 项 Balloon 并启动。JTAG 回读 `flags=00030000 valid=True`，HDMI 显示标题画面。未写外置游戏 Flash 或配置 Flash。
- 22:49:53 的 JTAG 记录显示槽 3 正在运行。23:16 复查时 User Code 仍为 `0x00001DBF`，JTAG 返回 `flags=20000000 valid=False menu=True`，HDMI 显示七项菜单，默认选中 Mario。两次采样之间没有连续记录按键电平，无法单凭这两次读数判定复位来源。按键触发逻辑由 RTL 仿真覆盖。
