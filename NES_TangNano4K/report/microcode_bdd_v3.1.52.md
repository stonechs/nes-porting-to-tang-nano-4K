# V3.1.52 6502 共享 BDD 微码

2027-01-01 · Tang Nano 4K · 基线 V3.1.51（`33162d6`）

## 移植范围

借鉴独立 6502 项目 `375050e` 的共享二元决策图（BDD）方法，替换 [MicroCodeJointLogic](../NES/fpganes/src/MicroCode.v) 原来的乘积项译码。每个节点按 `{IR, State}` 中的一位选择两个子节点。多个输出可以复用同一个子图。节点数只描述生成的逻辑结构，实际 LUT 数由 Gowin 映射决定。

[CPU](../NES/fpganes/src/cpu.v) 仍以 `NextIR` 和 `NextState` 访问微码。寄存器、复位优先级、时钟使能和状态跳转保持原样，未增加取指周期。4K 顶层继续启用 `NES_4K_DECODE_SLOT`。19 位操作码标志中有 16 位通过 OAM 的空闲时隙读取，只有 `MicroCode[27]` 和 `MicroCode[23:22]` 由逻辑译码提供。独立 6502 的综合结果无法直接套用到这里。

## 生成与验证边界

[生成器](../tools/generate_microcode_joint_lut.py) 从原始 L 表和 A、B 逻辑方程重建真值。低 19 位 L+A 对 1,115 个可达组合要求逐位相等，余下 933 个组合允许自由取值。高 19 位 B 对全部 2,048 个组合要求逐位相等，避免将状态相关的无关项引入操作码标志。原始表和备用译码路径仍在源码中。

在 `NES_TangNano4K` 目录执行以下命令。第一条仅检查，第二条重新生成。修改 CPU 状态转移时需同步检查生成器中的后继状态规则和仿真的闭包检查。

```powershell
py -3.12 -B tools/generate_microcode_joint_lut.py NES/fpganes/src/MicroCode.v --check --reachable tests/microcode_reachable.hex
py -3.12 -B tools/generate_microcode_joint_lut.py NES/fpganes/src/MicroCode.v --dont-care --reachable tests/microcode_reachable.hex
```

## 为什么要调整 BDD

独立项目按地址位 0 到 10 依次分解。直接移植后微码增加 33 LUT，整机增加 25 Logic。为此，在每次分解前先把当前位取 0 和取 1 时的两张表对齐。若所有需要确定的输出都没有冲突，就让两个分支共用一张表，跳过这次选择。例如某行一侧要求 1、另一侧为无关项时，两侧均可取 1。

按 4K 实际使用的 22 位输出筛选变量顺序，最终按 `{IR,State}` 的第 **2、1、5、0、7、6、3、4、8、9、10** 位依次判断。共做了 16 组整机构建，每组都用 Icarus 检查了微码等价性。下表列出选择过程中的代表结果。节点统计涵盖全部 38 位输出。

| 方案 | BDD 节点 | 微码 LUT | CPU 子树 LUT | 整机 Logic | 整机 CLS |
| --- | ---: | ---: | ---: | ---: | ---: |
| V3.1.51 乘积项 | — | 145 | 458 | 3,116 | 2,022 |
| 直接移植独立 6502 | 591 | 178 | 519 | 3,141 | 2,044 |
| 合并相容分支，沿用原顺序 | 496 | 152 | 491 | 3,150 | 2,044 |
| 合并相容分支，调整顺序，V3.1.52 | 451 | 131 | 471 | 3,108 | 2,032 |

选用本轮整机 Logic 最少的结果。相对 V3.1.51，微码减少 9.7%，CPU 子树增加 2.8%，整机 Logic 减少 0.26%。这次改动对整机面积的收益有限。

## 综合层次和实际布线

使用 Gowin V1.9.11.03 Education，在 4K 目录运行 `./build.ps1`。对照两版 `build/<版本>/impl/gwsynthesis/NES4K_syn_resource.html`，按 CPU 子树中各实例自身的 LUT 数累加。两版 CPU 子树均为 117 个寄存器、32 个 ALU 单元。

| CPU 综合层次 | V3.1.51 LUT | V3.1.52 LUT | 变化 |
| --- | ---: | ---: | ---: |
| `cpu` 本层 | 121 | 120 | −1 |
| `addgen` | 59 | 57 | −2 |
| `micro2` 及 `joint.logic_i` | 145 | 131 | −14 |
| `new_alu` 及 `addsub` | 109 | 139 | +30 |
| `pc` | 24 | 24 | 0 |
| **合计** | **458** | **471** | **+13** |

只改动了微码组合译码 RTL。综合器对 ALU、音频、JTAG 等未改动模块的映射也发生变化。表中 `new_alu` 的增量来自综合层次统计，无法据此推断硬件增加了算术功能。整机资源取自 `impl/pnr/NES4K.rpt.txt`。

| 布线后资源 | V3.1.51 | V3.1.52 | 变化 |
| --- | ---: | ---: | ---: |
| Logic | 3,116 | 3,108 / 4,608 | −8 |
| LUT | 2,985 | 2,977 | −8 |
| ALU | 131 | 131 | 0 |
| Register | 1,793 | 1,793 | 0 |
| CLS | 2,022 | 2,032 / 2,304 | +10 |
| BSRAM | 10 | 10 / 10 | 0 |

### 布线后时序

取自 `impl/pnr/NES4K_tr_content.html`。约束保持原样。

| 时钟 | 目标 MHz | V3.1.51 Fmax MHz | V3.1.52 Fmax MHz |
| --- | ---: | ---: | ---: |
| `clk_nes_ppu` | 5.357 | 8.724 | 8.863 |
| `clk_hyperram_user` | 75.000 | 79.646 | 79.221 |
| `clk_display_pixel` | 25.200 | 57.819 | 52.853 |
| `clk_nes_cpuram` | 5.357 | 36.214 | 28.225 |
| `clk_oam_tnd` | 10.714 | 50.281 | 53.786 |

表中各时钟的域内 Fmax 均高于目标。全局 STA 的 setup 违例端点从 618 降至 371，hold 均为 0。跨域路径未逐条复核，未完成时序签核。以上频率不能用来推算 6502 的指令吞吐量。

正式构建生成 `build/V3.1.52/impl/pnr/NES4K.fs`。本次文件 SHA256 为 `7d882c8a1c220cdc8411df78734369e5e40cad7ae47c2bc66383728527526e77`。

## 仿真与生成器测试

以下脚本在 4K 工程目录下通过 PowerShell 执行。微码和 Compact HyperRAM 使用 Icarus，CPU 指令与压力测试使用 Verilator。PC、加减器两项独立回归不依赖微码，选序后复跑了所有依赖微码的测试。

| 脚本 | 检查结果 |
| --- | --- |
| `tests/run_microcode_joint_tb.ps1` | 生成内容和可达掩码一致。与原表比较 1,115 个可达组合的完整输出和其余 933 个组合的操作码标志。后继闭包、CE 保持、复位优先级均通过。 |
| `tests/run_nestest_cpu_tb.ps1` | 匹配 5,003 条官方指令轨迹，覆盖 149/151 个官方操作码编码，自检地址 `$02` 和 `$03` 均为零。 |
| `tests/run_cpu_stress_tb.ps1` | 2,048 次写入与 2,048 次回读，最长插入 7 拍等待，结果为 `A5`。 |
| `tests/run_cpu_pc_equivalence_tb.ps1` | PC 等价比较 200,000 周期，INC/DEC 检查 512 组输入。 |
| `tests/run_cpu_gowin_addsub_tb.ps1` | 加减器检查 262,144 组输入。 |
| `tests/run_compact_hyperram_tb.ps1` | 启用 4K 译码时隙的整机仿真完成 71 次 CPU/DMA 访问，无漏请求。另通过 Mapper 0/1/2、USER1、HDMI 音频分频、PHY、MMC1 高位换页和 WRAM 测试。 |
| `tests/run_flash_tb.ps1` | Verilator 验证 6502 擦写服务、异常续槽拒绝、64 KiB MMC1 和 256 KiB UxROM 启动及换页、双槽删除、菜单加载、按键复位和 JTAG 回退。删除默认游戏后目录为 `4E344B01`，删除最后一款后为 `FFFFFFFF`。常驻程序启动用例在 11,989,088 拍后装入 65,536 字节 PRG 和 8,192 字节 CHR。 |

从 V3.1.51 的文件重新生成得到与本版一致的 RTL 和可达掩码。分别改动临时副本中的 RTL 和掩码，`--check` 均报告过期并保持文件不变。另用 `--no-dont-care` 在构建目录生成 603 节点的对照版，强制全 1 检查掩码后，Icarus 对 2,048 个组合的完整输出比较全部通过。当前工程使用 451 节点版本。

## 2027-01-01 实板验证

提交 `3758c37`，使用上述位流。Gowin Programmer 通过 FT2CH 通道 0 以 2.5 MHz 识别到一颗 GW1NSR-4C（ID `0x0100981B`）。执行 SRAM Program and Verify，校验成功，User Code `0x00009969` 与位流头一致。未改写 FPGA 配置 Flash 或外置游戏 Flash。

首次按旧记录尝试选择 1 号槽时，有效标记为零。重新读取目录确认 1 号槽头已擦除，现有 10 个游戏，默认槽为 3。随后使用源码版 `nes_flash.py` 和标称 1 MHz 的 USER1 接口，在游戏 CPU 暂停时逐字比对 PRG、初始 CHR、配置和有效标记。释放 CPU 后通过虚拟手柄发送按键并检查 USB3 Video 采集的 640×480 HDMI 画面。

| 游戏 | 启动方式 | Mapper | 一致的 32 位字数 | HDMI 观察 |
| --- | --- | --- | ---: | --- |
| Balloon | Flash 槽 3 | 0 | 18,434 | 从标题进入游戏，角色和敌人可见 |
| 挖地雷 | Flash 槽 12 | 1 | 18,434 | 按 Start 进入棋盘 |
| 魂斗罗 | Flash 槽 13 | 2 | 34,818 | 出现第一关字幕，继续采集到丛林角色和背景（`jungle.log`、`end.png`，槽 13 状态保持 `0x000DC302`） |
| Mario | JTAG 临时直载 | 0 | 18,434 | 进入 1-1，向右移动、跳跃、落地，背景随之滚动 |

Mario 运行期间从 USB3 Digital Audio 采样 2 秒，48 kHz、16 位立体声，左右声道去直流后的 RMS 均为 6,543.68，绝对峰值均为 32,768。仅确认存在音频信号，未评价音质。通过 JTAG 软件命令从 Mario 回到菜单，按 Start 启动默认的 Balloon，再按 Start 进入游戏。最后返回菜单，状态为 `flags=0x20000000, valid=False`。本次未按实体复位键，也未做长时间稳定性测试。日志和采集帧仅保存在本地 `build/V3.1.52/board/`。
