## 2027-01-02 · V3.1.56 有声版交付

[完整包](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.56/NES4K_V3.1.56.zip)包含实板版 `NES4K_V3.1.55.fs`、独立 Gowin 工程、Flash 工具和服务固件、无控制台虚拟手柄、[操作说明](../dist/V3.1.56/README.md)及 SHA256 清单。完整包 SHA256 为 `3ed84a3c73849b559bf73d42d8669895a2176449ddef0e35641e88a656839faa`。工程解压重建通过，54 个工程引用都可解析，生成位流与实板版只有时间注释不同。解压包工具离线测试 41 项通过。未包含游戏 ROM。

## 2027-01-02 · 实板配置与游戏存储

已将 V3.1.55 位流写入 FPGA 片内配置 Flash 并通过校验。执行 Reprogram 后读回 UserCode `0x00000438`，JTAG 确认进入菜单。外置游戏 Flash 的 1、2 号槽分别安装 Mario、Pig，两个镜像均通过完整回读。默认仍为 3 号槽 Balloon。未做物理断电重启测试。见[实板记录](../report/pad_gestures_v3.1.55.md#实板验证)。

## 2027-01-02 · V3.1.56 虚拟手柄无控制台启动

PC 端新增 [双击入口](../tools/virtual_controller.pyw)，原有 [Python 脚本](../tools/virtual_controller.py) 也会在访问 JTAG 前自动切换到同目录的 pythonw，启动失败弹窗提示。手柄单元测试 8 项和工具回归 33 项通过。Windows Python 3.12 下用模拟 FTDI 和隐藏的真实 Tk 窗口检查 py、python、pyw、pythonw 四种启动方式，均只创建一个手柄窗口，运行时无控制台，通道和带空格的 DLL 路径保持不变。未占用单板。RTL 和启动程序无修改，沿用 V3.1.55 位流，未重新构建或下载。

## 2027-01-02 · V3.1.55 三击换向

双击按住重复当前方向，三击切换并记住新方向。单次长按 3 秒触发 Start 或 Select，方向长按保持不变。启动 ROM 与 V3.1.54 一致。手柄双仿真、5 项 Python 测试、3 项 6502 菜单回归和整机构建通过。布线后 3,182 Logic、1,835 Register、2,059 CLS、10 BSRAM。全局 STA 报告 614 个 setup、0 个 hold 违例端点。实板 SRAM 和片内配置 Flash 均通过编程校验。见[验证报告](../report/pad_gestures_v3.1.55.md)。

## 2027-01-02 · V3.1.54 板载手柄手势

FPGA 识别短按 A/B、双击按住的交替方向和 5 秒 Start/Select，合并 PC 状态后写入同一手柄寄存器。两颗板载键同时按满 10 秒复位。菜单仅按标准 A+B 请求删除，松开后单按并松开 A 确认，B 取消。手柄双仿真、38 项 Python 测试、8 项 Flash 回归和整机构建通过。布线后 3,220 Logic、1,835 Register、2,059 CLS、10 BSRAM。全局 STA 报告 619 个 setup、0 个 hold 违例端点。后续实板 SRAM 编程校验通过，JTAG 确认进入菜单。见[验证报告](../report/pad_gestures_v3.1.54.md)。

## 2027-01-01 · V3.1.53 板载菜单按键

菜单中左键启动，右键向下。两键同步后写入虚拟手柄状态寄存器，取消原有两帧消抖。游戏中保留左键复位回菜单，右键无操作。手柄和 6502 菜单仿真通过。布线后 3,112 Logic、1,803 Register、2,033 CLS、10 BSRAM。全局 STA 报告 348 个 setup、0 个 hold 违例端点。实板 SRAM 写入校验成功，JTAG 确认进入菜单，未直接验证实体按键。片内配置 Flash 仍为 V3.1.52。见[验证报告](../report/menu_keys_v3.1.53.md)。

## 2027-01-01 · V3.1.52 6502 共享 BDD 微码

从独立 6502 项目移植共享 BDD 译码，针对 4K 实际使用的输出调整变量顺序，保留 OAM 译码时隙、取指时序和备用微码表。16 组候选通过可达状态等价检查。微码、CPU、HyperRAM 整机和 Flash 启动等 7 项回归通过。最终版微码 131 LUT，CPU 子树 471 LUT。整机布线为 3,108 Logic、1,793 Register、2,032 CLS、10 BSRAM。STA 报告 371 个 setup、0 个 hold 违例端点。

提交 `3758c37` 的位流通过实板 SRAM 编程校验。Flash 启动 Balloon、挖地雷、魂斗罗，JTAG 临时加载 Mario，四款均通过回读和 HDMI 画面检查。已验证由游戏返回菜单并用 Start 启动默认游戏，未改写 Flash。见[设计与验证报告](../report/microcode_bdd_v3.1.52.md)。

## 2026-12-31 · V3.1.51 USER1 配置写入优化

保留 22 位字计数器与完整入口译码，进入 META 后仅用地址第 2 位选写。JTAG 综合从 299 降至 291 LUT，整机布线后为 3,116 Logic、1,793 Register、2,022 CLS、10 BSRAM。6 项 RTL 和 39 项 Python 测试通过。全局 STA 报告 618 个 setup、0 个 hold 违例端点。实板从外置 Flash 启动两款 MMC1 和一款 UxROM，回读与 HDMI 画面均已检查。魂斗罗首次 JTAG 直载出现红屏，随后三次直载均进入第一关，原因待查。见[验证报告](../report/jtag_meta_v3.1.51.md)。

[V3.1.51 完整包与说明](../dist/V3.1.51/README.md)使用实板验证过的位流和新版 `nes_flash.py`。直载用 `load`，安装用 `install`。解压工程重建的位流仅生成时间注释不同，6502 服务程序逐字节一致。

## 2026-12-31 · V3.1.50 USER1 线性寻址

JTAG 字地址计数器扩至 22 位，取消 64 KiB 分页，通过现有 HyperRAM 接口直接访问 4 MiB。CHR、配置和有效字移至 `0x800000`、`0x802000` 和 `0x802004`。请配套使用源码版下载工具。整机 3,154 Logic、1,793 Register、2,017 CLS、10 BSRAM。STA 报告 371 个 setup 和 0 个 hold 违例端点。已验证跨 64 KiB 连续访问、末字地址、越界保护及 MMC1 工作 RAM，未上板。见[使用说明](flash_boot.md)和[验证报告](../report/jtag_linear_v3.1.50.md)。

## 2026-12-31 · V3.1.49 Mapper 2 和 Mapper 1 + CHR RAM

新增 UxROM、MMC1 换页与 MMC1 易失工作 RAM。源码版 `nes_flash.py load` 可直载，`install` 会连续分配 1～8 槽。旧 NROM 槽位不动。37 项 Python 测试、Mapper 与 HyperRAM 仿真、6502 从 SPI 启动及菜单删除验证通过。整机构建为 3,177 Logic、1,789 Register、2,059 CLS、10 BSRAM。STA 报告 363 个 setup 和 0 个 hold 违例端点，未实板验证。见[使用说明](flash_boot.md)和[验证报告](../report/mapper_v3.1.49.md)。

## 2026-12-31 · V3.1.48 游戏下载工具交付

[完整包与使用说明](../dist/V3.1.48/README.md)包含临时直载、外置 Flash 安装和虚拟手柄。沿用 `0973c6c` 的实板位流，脚本可在解压目录直接加载配套的 1 KiB 服务程序。解压工程重新汇编得到相同的服务程序，Gowin 位流仅生成时间注释不同。32 项 Python 回归通过。发布包离线检查覆盖自动选槽参数、驱动路径和固件缺失提示。本次打包未重新烧写板卡。

## 2026-12-30 · V3.1.48 板载复位回菜单

游戏中按 USB-C 左侧 USR_KEY_2 复位 NES，重新进入 6502 菜单。Flash 专项、按键复位仿真、32 项 Python 测试及整机构建通过。实板启动 Balloon 后，复查 JTAG 和 HDMI 时已回到七项菜单，默认选中 Mario。未直接采集按键电平。布线后 3,010 Logic、1,762 FF、2,023 CLS、10 BSRAM。STA 仍有 323 个 setup 违例端点。见[使用说明](flash_boot.md)与[验证记录](../report/flash_boot_v3.1.48.md)。

## 2026-12-30 · V3.1.47 自动分配与删除

安装时可省略槽号。菜单按 X 请求删除，松开后按 Z 确认或 X 取消。PC 支持 `list` 和 `delete`。实板在空白槽 8 先后完成自动安装、菜单删除、复用和 PC 删除，测试后判空通过。槽 1～7 全部镜像及默认目录首页比对通过。删除默认游戏和最后一个游戏仅做仿真。Flash 专项、32 项 Python 测试及整机构建通过，资源与上一版相同，启动 ROM 余 175 字节。STA 仍有 348 个 setup 违例端点。见[操作说明](flash_boot.md)与[实测报告](../report/flash_boot_v3.1.47.md)。

## 2026-12-30 · V3.1.46 文件名槽头

新槽前 128 字节保存文件名，6502 只接受 N4K1。旧格式已移除。原默认目录未改动。实板重写槽 1～3 的 Mario、Pig 和 Balloon，各核对 41,216 字节 Flash 和 18,434 字的加载结果，菜单和手柄启动通过。启动 ROM 占用 1,448 字节，整机仍为 3,021 Logic、1,758 FF、2,012 CLS、10 BSRAM。Flash 仿真与 25 项 Python 测试通过，STA 仍有 348 个 setup 违例端点。见[操作说明](flash_boot.md)与[实测报告](../report/flash_boot_v3.1.46.md)。

## 2026-12-30 · V3.1.45 6502 游戏菜单

冷启动在 HDMI 上列出有效游戏，默认槽作为初始选项，↑/↓ 选择，Enter 启动。PC 可执行 `menu` 返回菜单或 `select 0` 直接启动默认槽。菜单、字库、引导和向量共占 1,585 / 2,048 字节。布线后 3,021 Logic、1,758 FF、2,012 CLS、10 BSRAM。启动及服务仿真通过，实板通过菜单启动三款游戏，各完整回读 18,434 个字，未改动 Flash。全局仍有 348 个 setup 违例端点。详见[使用说明](flash_boot.md)和[菜单截图及测试](../report/flash_boot_v3.1.45.md)。

## 2026-12-30 · V3.1.44 SPI Flash 与 JTAG 解耦

6502 独占 SPI，选槽和服务回复复用 PRG、CHR 及卡带元数据。原游戏槽和普通 USER1 直载仍可用，管理 Flash 请配套使用新版位流、`nes_flash.py` 和 `service.bin`。整机布线后 2,998 Logic、1,758 FF、2,021 CLS、10 BSRAM，较 V3.1.43 节省 64 Logic、40 FF。Flash、JTAG、NROM 仿真和 21 项 Python 单测通过。实板 SRAM 校验、三槽完整回读、ID 和故意比对失败的 CHR 回复、直载后重选默认游戏均通过。追加实板测试通过。槽 63 首个空白 4 KiB 扇区写入、比对、擦除后逐字节确认恢复为 FF。三款游戏均响应 Start，采集卡确认了画面变化和音频信号。未做断电重启或主观听音，仍有 333 个 setup 违例端点。详见[操作说明](flash_boot.md)和[资源与验证报告](../report/flash_boot_v3.1.44.md)。

## 2026-12-30 · V3.1.43 去除软件 CRC

6502 启动程序及 PC 镜像工具移除 CRC。启动 ROM 从 795 字节降至 224 字节，实板重载默认游戏从 3.61 秒降至 1.92 秒。原有三个槽的完整回读、旧槽校验、Flash 专项仿真和 17 项 Python 单测通过。新镜像需要新版位流，启动无法自动检测 PRG、CHR 损坏。最终资源保持 3,062 Logic、1,798 FF 和 10 块 BSRAM，STA 仍有 592 个 setup 违例端点。详见[操作说明](flash_boot.md)及[六组综合对照与实板验证](../report/flash_boot_v3.1.43.md)。

## 2026-12-30 · V3.1.42 独立 BSRAM 启动 ROM

第 10 块 BSRAM 保存 6502 启动程序和 CRC 表。CPU 从 SPI 读取原有游戏槽，通过 HyperRAM 字节写和 PPU 端口填充游戏内存。实板自动启动 Mario、选槽及三款游戏完整回读、原有 JTAG 直载通过。选槽 0 重载默认游戏约 3.61 秒。最终布线 3,062 Logic、1,798 FF、10 块 BSRAM。未写 Flash，未验收画面和声音，STA 仍有 592 个 setup 违例端点。详见[操作说明](flash_boot.md)及[回归记录](../report/flash_boot_v3.1.42.md)。

## 2026-12-30 · V3.1.41 外置 Flash 游戏槽

同一位流通过 6502 安装游戏，通过只读加载器启动。Mario、Pig、Balloon 分别写入槽 1～3，逐款从 Flash 加载并回读 18,434 个字通过。选择 Pig 后重配 SRAM，自动载入默认槽 1 的 Mario，完整回读通过。布线后 3,213 Logic、1,789 FF、9 BSRAM，专项仿真与 17 项 Python 单测通过。未写 FPGA 配置 Flash，未做断电和视听验收，全局 STA 仍有 setup 违例。详见[操作说明](flash_boot.md)和[验证记录](../report/flash_boot_v3.1.41.md)。

## 2026-12-30 · 同步主线目录

4K 回归目录统一为 [tests/](../tests/)，包含 V3.1.40 新增的加减法测试在内共 137 个文件。清理根目录的[旧实验记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.40/EXPERIMENT.md)、9K 工程的两份解析缓存和 4K 独立诊断工程。历史诊断源码可在 [V3.1.40 标签](https://github.com/stonechs/nes-porting-to-tang-nano-4K/tree/V3.1.40/NES_TangNano4K/diagnostics) 查看。9K 和 4K 主工程的 RTL、约束及发布包保持原样。本次核对了全部 137 个迁移文件和 33 个专项入口，PowerShell 语法检查、6 项 Python 单元测试及微码仿真通过。

## 2026-12-30 · V3.1.40 有声版交付

[发布交付件](../dist/V3.1.40/README.md)包含实板验证位流、Gowin 工程、USER1 加载器、虚拟手柄、依赖脚本和 SHA-256 清单。硬件对应 `61006f4`，主线构建脚本对应 `db0f45e`。使用交付工程解压重建，51 个工程引用完整，位流与实板版仅生成时间注释不同。本次未重新下载至单板。

## 2026-12-30 · V3.1.40 构建输出按版本归档

`build.ps1` 和 `run_all.tcl` 读取 `VERSION`，将 Gowin 工程及输出写入 `build/V3.1.40/`。仿真、等价检查和测试日志使用同版本的 `sim/` 目录。原有构建记录保留历史路径，当前路径见[构建说明](../README.md)。

分别从仓库根目录和 4K 目录运行构建，51 个工程输入路径一致。与原目录下的主线位流逐字节对比，仅生成时间注释变化。布线后为 2,815 Logic、1,672 FF、1,964 CLS、9 块 BSRAM，STA 仍报告 276 个 setup 和 0 个 hold 违例端点。微码、CPU PC、Gowin HyperRAM 整字访问、精灵等价检查通过。旧 `impl/` 下 988 个文件的路径、大小和修改时间未变。本次未改 RTL，未重新上板。

## 2026-12-30 · V3.1.40 合入 master

合入 `exp/nes3139-cpu` 至 `61006f4` 的四个提交，保留主线文档和报告布局。RTL 与实验版一致。新增 Gowin 加减法穷举测试，33 个专项脚本、共享 PPU 启动及 nestest 对照通过。主线重建位流与实板版仅生成时间注释不同，本次未重新上板。详见[资源、时序及验证记录](../report/jtag_sampling_v3.1.40.md)。发布包仍为 V3.1.31。

## 2026-12-30 · 验证报告归档

版本验证、资源优化和专项诊断记录已归入 [report/](../report/README.md)。设计方案与项目状态仍在 docs/。历史交付件沿用原路径，旧链接通过迁移说明指向新报告。

## 2026-12-30 · 4K 测试目录迁移

将 135 个测试文件集中到 [tests/](../tests/)，调整脚本对 RTL、工具、参考数据和仿真输出的相对路径。Gowin 工程、RTL 和发布包保持原样。从仓库根目录执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1`，32 个专项脚本和共享 OAM、调色板的 NROM 启动测试全部通过。

单独运行 Python 测试发现并通过 6 项用例，其中 5 项虚拟手柄测试也由主回归执行。`run_nestest_cpu_tb.ps1` 对照 5,003 条参考轨迹全部匹配，`check_sprite_equivalence.py` 的 4 项等价检查通过。本次仅验证测试工具和仿真，未重新综合或上板。

## 2026-12-29 · GitHub Pages 在线播放

原始 MP4 链接返回 `application/octet-stream`，浏览器会提示下载。已将三段视频、截图和播放器单独发布到 [GitHub Pages](https://stonechs.github.io/nes-porting-to-tang-nano-4K/)（`gh-pages` 分支，`149a4ea`）。README 的截图和时长链接直达各自的 MP4。离线版仍可用浏览器打开 `NES_TangNano4K/docs/videos/index.html`。

线上三段 MP4 均返回 `video/mp4`，字节范围请求返回 HTTP 206。Edge 实测在播放页点击三个封面均能播放并解码音频，切换时自动暂停上一段。更新媒体时需同步发布分支的 `videos/`、`screenshots/` 和根目录 `index.html`，主线提交不会自动同步到该分支。

## 2026-12-29 · 三段独立 HDMI 实机录像

沿用板上的 V3.1.40 开发配置和 V3.1.31 USER1 工具。Pig、Mario、Balloon 各自通过 18,434 字全量回读，RESUME 均为 `0x00`。虚拟手柄按 Start 进入游戏，分别保留 [Pig 18 秒](videos/pig.mp4)、[Mario 15 秒](videos/mario.mp4) 和 [Balloon 17 秒](videos/balloon.mp4) 的连续片段。板上最后运行 Mario，未重写位流或 Flash。

采集卡输出 640×480、30 fps 和 44.1 kHz 双声道。原始音频有直流偏移，部分采样触及负满量程。导出时用 30 Hz 高通去除偏移，降低 3 dB 并在首尾短暂淡入淡出，未加入外部音轨。三段 H.264/AAC MP4 均已完整解码、抽帧检查并测得有效音频，未做听感验收。首页使用仓库内相对链接，未上传 GitHub 附件。

## 2026-12-29 · 4K 首页与实板截图

更新仓库根目录 README，区分下载包 V3.1.31、主线 RTL V3.1.36（`401385e`）和本地实板版 V3.1.40（`61006f4`）。资源对照引用各版本已有的 Gowin 布线结果，本次未改 RTL 或重建位流。

在板上已有的 NES 配置下，使用 V3.1.31 的 USER1 脚本依次加载 Pig、Balloon、Mario，三次均通过 18,434 个字全量回读，RESUME 为 `0x00`。通过虚拟手柄进入游戏，从 HDMI 采集 640×480 画面，原帧保存在 [screenshots](screenshots/)。最终保留 Mario。此次未写配置 Flash，未复测音频或长期稳定性。

## 2026-12-25 · V3.1.40 恢复 USER1 两级采样

保留 V3.1.39 CPU 优化，恢复 V3.1.31 的 USER1 两级采样。JTAG、PRG 和 Compact HyperRAM 专项通过，Gowin 构建和 SRAM 校验成功。Mario 18434 字全量回读一致，CPU 暂停已解除。随后确认进入游戏后有声，实机录像见 12 月 29 日记录。STA 仍有 276 个 setup、0 个 hold 违例端点。见[验证记录](../report/jtag_sampling_v3.1.40.md)。

## 2026-12-25 · V3.1.39 CPU 纯 LUT 微码优化

在 `exp/nes3139-cpu` 以 V3.1.38（`a99192c`）为基线，比较 32 组整机实现。微码允许控制字子集共享，按 LUT4 估算代价并删除冗余 OR 输入。4K 加减法采用 Gowin ALU 模式 2。保留原有 B 表时隙，进一步使用 BSRAM 存放微操作序列的方案留作备选。

CPU 综合 LUT 473 → 447（−5.50%），其中微码 160 → 129。CPU 仍为 32 ALU、117 FF。整机布线 Logic 2840 → 2815，CLS 1973 → 1956，FF 1667、BSRAM 9/10 不变。两次构建资源一致。STA 报告 293 个 setup 和 0 个 hold 违例端点，全局时序未签核。

微码、原生加减法 262144 组输入及 60000 拍双 CPU 对照通过。CPU 压力、PC、共享 PPU 启动、Compact HyperRAM 和 DMA 专项通过。随后实板首字回读失败，处理结果见 V3.1.40。见[设计、候选比较与验证记录](../report/cpu_area_v3.1.39.md)。

## 2026-12-25 · V3.1.38 回退 APU 组合查表

在 `exp/nes3137-alu` 上以 V3.1.37（`315c9cc`）为基础，仅将 `apu.v`、`nes.v` 和 `apu_slots_tb.sv` 恢复到 V3.1.36（`401385e`）。已逐文件核对，保留 V3.1.37 的 CPU、PPU、HDMI、Simple2x 和启动 LFSR 优化。

四通道运行时计算 `Pulse1 + Pulse2` 和 `3 × Triangle + 2 × Noise`，恢复 7 位索引。共享 SDPB 的 16 位字地址 0–75 为 TND 表，96–126 为 Pulse 表，128–159 为次级 OAM，256–511 为操作码译码。512–1023 不再存储音量组合表。保留原来的三点读取时序和 16 位混音加法。

Gowin V1.9.11.03 Education 执行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1`，综合、布局布线及位流生成完成。对照 V3.1.37，APU 综合层级从 309 LUT、11 ALU 变为 310 LUT、24 ALU，共享存储层级仍为 25 LUT、16 ALU。整机布线 LUT 2700 → 2729，ALU 92 → 111，Logic 2792 → 2840，FF 1667 不变，CLS 1960 → 1973，BSRAM 仍为 2 SP + 7 SDPB。其他层级映射也有波动，整机差值不能全部归给 APU。

像素、HyperRAM 用户、PPU、共享 SDPB 的同域 Fmax 分别为 52.145、78.540、11.273、47.988 MHz。全局 STA 报告 268 个 setup、0 个 hold 违例端点，尚未签核。位流 `NES/fpganes_4k/impl/pnr/NES4K.fs` 的 SHA256 为 `1D24B46BCFB34E01F1A7CD425DE77C0E28A7794E194A324D4DBED518098D3288`。

专项仿真 `run_apu_slots_tb.ps1` 通过 10 万拍四通道、状态、IRQ 和 PCM 对照。`run_apu_rom_tb.ps1` 通过 6293 组完整混音、2356 组共享与本地四通道混音、6261 次 OAM 对照和 35000 个动态样本检查。`run_nrom_prg_start_tb.ps1 -SharedPPU` 在等待 0、7、30 拍时均启动成功。报告及日志在本地 `NES/fpganes_4k/impl/alu38/`。未运行全量回归，尚未上板，待复核实板声音和画面。

## 2026-12-25 · V3.1.37 各模块 ALU 优化

以 V3.1.36（`401385e`）为基线，在 `exp/nes3137-alu` 比较七组布线。选择 CPU 栈指针分段更新、PPU 分段进位、APU 音量组合查表、HDMI 与缩放计数优化及启动 LFSR。整机 ALU 184 → 92，LUT 2697 → 2700，Logic 2881 → 2792，FF 1676 → 1667，CLS 1971 → 1960，BSRAM 仍为 9/10。

CPU、PPU、APU、Simple2x、HDMI 与共享内存启动专项通过。全局 STA 仍有 277 个 setup、0 个 hold 违例端点。尚未上板，下一步复核启动、画面边缘与四通道声音。见[方案对照、地址表与回归记录](../report/alu_v3.1.37.md)。

## 2026-12-25 · V3.1.36 保留 JTAG 采样精简

基于 V3.1.35（d9c02d8），恢复 PRG_START 状态，保留 USER1 单级采样。四组独立综合和布线表明，PRG 状态修改使整机 LUT 增加 17 个。单级采样仍需实板验证亚稳态与 TCK 裕量。对照报告在本地 NES/fpganes_4k/impl/lut_attribution/。

本版重新完成 Gowin 综合和布线，LUT 2697、ALU 184、FF 1676、CLS 1971、BSRAM 9/10。STA 有 265 个 setup、1 个 hold 违例端点，全局时序未签核。位流 SHA256 为 C22E00227E8F1E05ADB7F98DCDF2C4284718C5388A96CB50DFB2693E16ABCF46。

PRG 字读写、JTAG 忙保护、USER2 扫描和 USER1 到 HyperBus 的 Mario 端到端仿真通过。端到端使用 LiteX 模型。日志在 NES/fpganes_4k/impl/jtag36/。本版尚未上板。

## 2026-12-25 · V3.1.35 JTAG 与 PRG 桥调整

基于 V3.1.32（7a5c27f），参考本机 GoWinJtagLoader v0.0.7（f781bb2）。USER1 的 TCK、TDI、Capture/Shift、Update、USER1 输入由两级采样改为一级，保留 TCK 历史位、NES 手柄命令和 USER2 协议。异步输入存在亚稳态风险，需要目标板验证。PRG 请求直接进入等待 ACK 状态，省去 PRG_START 周期。ACK 撤销握手保留。活动 Compact PHY 已直接使用请求数据和掩码，本次未改其物理时序。

Gowin V1.9.11.03 Education 综合及布线完成。相对本机重建 V3.1.32，LUT 2697 → 2714，FF 1681 → 1676，CLS 1971 → 1969，BSRAM 9/10。STA 报告 266 个 setup、0 个 hold 违例端点，全局时序尚未签核。位流 SHA256 为 C40A1C7417196D57EA74AA90A01FE70DC235C47551A9E82E14D1F0613ED22DA6。

JTAG 透传、PRG 字读写、忙保护、USER2 扫描、Compact HyperRAM、Gowin 主机适配器掩码及 USER1 到 HyperBus 的 Mario 仿真通过。端到端使用 LiteX 模型。Windows 下仿真程序需使用 WinLibs 运行库路径，已在干净环境运行。日志在本地 NES/fpganes_4k/impl/jtag35/。本次尚未上板验证或发布位流。

## 2026-12-25 · 主线恢复 V3.1.32

按用户决定，主线从 V3.1.33（`46517b6`）恢复到 V3.1.32（`36f6dfd`）的设计。四通道 APU 恢复 4 × 65 位寄存器轮转，保留 CPU 共享微码控制字。同步恢复 USER1 扫描和 ACK 寄存器、时钟、约束及测试。与 `36f6dfd` 比较，除历史记录和状态文档外没有差异。V3.1.33 的 FF 优化使 LUT 增加 94、FF 减少 172，CLS 不变。V3.1.34 保留在 `exp/nes3133-ff`，实板两次无声的原因尚未定位。

在 `D:\2026work\hi631nes-work\main\NES_TangNano4K` 运行 `build.ps1`。Gowin V1.9.11.03 Education 完成综合、布局布线及位流生成。Logic 2881/4608（2697 LUT、184 ALU），FF 1681，CLS 1971，BSRAM 9/10，与[原构建记录](../report/cpu_area_v3.1.32.md)一致。STA 报告 538 个 setup、0 个 hold 违例端点，全局时序未签核。重建位流 `NES/fpganes_4k/impl/pnr/NES4K.fs` 的 SHA256 为 `D715EE888FD4646ED12AC1821791DA6552246AD909422F41756197E14FE3304F`，与原记录的哈希不同。本次没有上板，游戏、声音及操作待实板验证。

八项专项回归通过，覆盖 APU 10 万拍对照、联合微码、JTAG 透传、PRG 字读写、USER2 扫描、共享 PPU 启动、HDMI 和 USER1 到 HyperBus 的端到端仿真。最后一项使用 LiteX 模型。首次共享 PPU 启动仿真因 PATH 运行库冲突退出，恢复干净环境后完整脚本通过，等待 0、7、30 拍均通过。未运行全量 test.ps1。本地日志在 `NES/fpganes_4k/impl/rollback32/`。

## 2026-12-24 · V3.1.33 整机 FF 优化

基于 V3.1.32（`36f6dfd`），本地分支 `exp/nes3133-ff`。APU 复用次级 OAM、混音及译码所在 SDPB，USER1 复用移位寄存器接收读 ACK。布线后 FF 1681 → 1509（−10.23%），BSRAM 保持 9/10，CLS 保持 1971，Logic 2881 → 2975。九项回归通过，含四通道 10 万拍、软复位、共享精灵流水线与 TDO 连续读。位流已写入 SRAM 并校验成功，Mario 全量回读一致，已解除暂停。声音、画面和操作待人工确认。全局 STA 仍有 390 个 setup、0 个 hold 违例端点。见[设计与验证记录](../report/soc_ff_v3.1.33.md)。

## 2026-12-24 · V3.1.32 CPU 控制字共享

本地实验分支 `exp/nes3132-cpu` 基于 V3.1.31（`d1dd7f4`），合并重复的 L+A 控制字。完整 CPU 综合 LUT 552 → 477（−13.59%），ALU 47、FF 117 不变。整机布线 Logic 2972 → 2881，BSRAM 保持 9/10。微码、CPU、PC 和共享 PPU 启动专项通过。全局时序未签核，待上板复核。见[设计与验证记录](../report/cpu_area_v3.1.32.md)。

## 2026-12-24 · V3.1.30 地址恢复与音频 LFSR

恢复 USER1 16 位字地址及原读回选择，HDMI 音频改用 10 位 LFSR。专项回归和 Gowin 构建通过，Logic 2813/4608，较 V3.1.29 增加 10。全局 STA 尚未签核，实板待验证。见 [设计与验证记录](../report/jtag_hdmi_lfsr_v3.1.30.md)。

## 2026-12-24 · V3.1.29 实板验证

位流写入易失 SRAM 并校验成功。Mario 全量回读 73,736 字节一致，已解除 CPU 暂停。用户确认 Mario 实板测试成功，未分别记录显示、声音及操作细节。见 [验证记录](../report/area_v3.1.29.md)。

# 4K NES 项目状态

## 2026-12-24 · V3.1.31 CPU 微码联合 LUT

合入 L+A+B 联合 LUT 和可达状态 don't-care 优化。布线 Logic 2813 → 2972，BSRAM 10 → 9。专项与 CPU 回归通过，SRAM 校验及 Mario 全量回读通过，采集观察到画面变化。音频、手柄和长期运行未单独验证，全局时序未签核。见[设计与验证记录](../report/microcode_joint_v3.1.31.md)。


## 2026-12-24 · V3.1.29 四通道与指令译码时分复用

从 V3.1.28（`2eb9634`）建立本地 `exp/nes329-area`。两次布线 Logic 3142 → 2803（−10.79%），FF 1573 → 1672，空闲 CLS 325 → 344，BSRAM 10/10。共享 SDPB 读时隙，用同一套运算电路依次更新四个 APU 通道。混音序列固定延后约 0.933 µs。10 个专项脚本通过，含 10 万次 APU 使能、256 种译码、共享模式启动及 CPU/DMA 集成。全局 251 个 setup、0 个 hold 违例端点，未签核。待用 `build/final/NES4K.fs` 上板确认。详见[优化、时序与验证](../report/area_v3.1.29.md)。

## 2026-12-24 · V3.1.28 单字 HyperRAM 控制器

基于 V3.1.27（`5f14ebf`），在 `exp/nes328-area` 用专用 32 位单字控制器替换默认的 Gowin HyperRAM IP 与适配桥。原路径可通过 `NES_4K_VENDOR_PHY` 选择。两次整机布线的 Logic 均由 3789 降至 3142（−17.08%），FF 2259 → 1573，空闲 CLS 142 → 325，BSRAM 10/10。既有 21 组回归、新增引脚与 CPU/DMA 集成测试通过。CPU 和 DMA 的 71 次外存访问在模型中均赶上首次采样。全局 STA 有 325 个 setup、0 个 hold 违例端点。2026-12-24 使用提交 `f83a1f8` 的复建位流完成一次易失 SRAM 下载及校验，两轮互补的 64 KiB PRG 图案回读均无错误。Pig 载荷 73,736 字节全部匹配，已解除暂停，后续三次 USER2 均为 0x00。随后 Mario 全量回读通过，用户确认游戏运行成功。音频、手柄和长期运行尚未单独确认。详见[资源、协议假设、仿真与位流](../report/compact_hyperram_v3.1.28.md)。

## 2026-12-24 · V3.1.27 精灵图案移位复用

从发布提交 `6757153` 建立 `exp/nes327-area`。精灵槽复用图案右移通路，保留第 0 位原装载时刻。整机布线 Logic 3860 → 3789，FF 保持 2259，空闲 CLS 127 → 142，BSRAM 10/10。两次构建的位流仅生成时间不同。19 组专项仿真与 4 项 SpriteSet 等价检查通过。HyperRAM 用户域 Fmax 由 88.952 降至 77.083 MHz，仍高于 75 MHz 目标。全局 STA 未签核，799 个 setup 和 0 个 hold 违例端点。尚未上板，下一步使用 `build/final/NES4K.fs` 验证。见[方案、复现和验证记录](../report/sprite_shift_v3.1.27.md)。

## 2026-12-24 · V3.1.26 精灵和 HDMI 显示优化

基于 V3.1.25（`c0f0a4c`），本地分支 `exp/nes326-area`。复用精灵 DMA 源地址和 HDMI 光栅，调整精灵 X 计数编码和 Simple2x 五拍缩放。整机布线 Logic 3980 → 3860，FF 2297 → 2259，空闲 CLS 110 → 127，BSRAM 10/10。19 组专项仿真通过，两次构建的配置数据相同。PPU、HyperRAM 用户、HDMI 像素域内检查通过，全局 STA 仍有 810 个 setup、0 个 hold 违例端点。2026-12-24，提交 `ce41dd7` 的 E 复建位流已写入单板易失 SRAM 并校验通过。Pig 全部 73,736 字节回读一致，CPU 暂停已解除。显示、音频及手柄尚未确认。详见[候选对照、验证范围和复建位流](../report/sprite_video_v3.1.26.md)。

主线已快进到 `afd0eba`，包含 V3.1.24 至 V3.1.26 的优化。[V3.1.26 交付目录](../dist/V3.1.26/) 包含上板位流、Gowin 工程 ZIP、加载器、虚拟手柄及两份依赖脚本。独立解压后重建通过，位流仅第 19 行生成时间不同。四个脚本的帮助命令均通过，离线测试通过 10 项，缺少 Mario 参考文件的 1 项跳过。

## 2026-12-24 · V3.1.25 主 OAM 与调色板共享 BSRAM

从已上板的 V3.1.24（`1a9f0ac`）建立 `exp/nes325-area`。选用方案 C，布线 Logic 4130 → 3980，FF 2448 → 2297，空闲 CLS 50 → 110，BSRAM 10/10。两次构建的配置数据一致。15 项专项仿真通过，含默认 NROM 启动。新旧 PPU 对照 93,836 拍、CPU 在三档模拟 PRG 应答延迟下读写 $2004 / $2007 均通过。全局 STA 仍有 800 个 setup、0 个 hold 违例端点，全局时序未签核。提交 `3a3656f` 的 C 复建位流已通过实板 SRAM 校验，Pig 全部 73,736 字节回读一致，CPU 暂停已解除。用户确认 Pig 实板显示正常。声音及其他游戏尚未验证。见[资源、时序、仿真与位流记录](../report/ppu_palette_v3.1.25.md)。

## 2026-12-24 · V3.1.24 共享二级 OAM 和四通道混音表

实验分支 `exp/nes324-area`，从主线 `83ecbb3` 开始。共享 SDPB 后布线 Logic 4211 → 4130，FF 2437 → 2448，空闲 CLS 38 → 50，BSRAM 10/10。整机构建、共享存储和四通道逐拍对照、精灵流水线、时钟与 NES 启动专项通过。全局时序未签核。`123728d` 的 E 版位流已通过实板 SRAM 校验，Pig 全量回读通过，CPU 暂停解除。用户随后确认实板工作正常。未独立采集 HDMI 画面和声音。见[设计、构建与调试记录](../report/oam_tnd_v3.1.24.md)。

## 2026-12-23 · V3.1.23 二级 OAM 与混音表优化

基于 V3.1.22 的 `dc7e5b7`，本地分支 `exp/nes323-ppu-area`。四通道混音表改用逻辑，将腾出的 BSRAM 分给二级 OAM。整机 4281 → 4211 Logic，2678 → 2437 FF，空闲 CLS 31 → 38，BSRAM 仍为 10/10。八项专项回归和整机构建通过，三个主要域的域内时序满足目标。全局 960 个 setup、0 个 hold 违例端点，时序未签核。2026-12-24，`bea7866` 对应的 C 版位流通过实板 SRAM 校验，Pig 全量回读通过并解除 CPU 暂停。用户确认实板运行正常。见[方案、验证和位流记录](../report/ppu_oam_area_v3.1.23.md)。

## 2026-12-23 · V3.1.22 双 Pulse 扫频复用

在 `exp/nes322-pulse` 上基于 `6a5b8cc`，两路含共享扫频器 278 → 261 LUT、22 → 11 ALU，APU 554 → 531 LUT。整机 4281/4608 Logic、2678 FF、2273/2304 CLS、10/10 BSRAM。五项专项回归和整机复建通过。两段半周期 setup 余量至少 69.270 ns，全局 970 个 setup、0 个 hold 违例端点，时序未签核。SRAM 位流下载与 Pig 全量回读通过。无头测试未采集画面和音频。时序未签核。见[设计及调试记录](../report/pulse_sweep_v3.1.22.md)。

## 2026-12-23 · V3.1.21 APU 单板验收

分支 `exp/nes320-apu-area` 基于 HDMI 第二轮 `722e1be`，四通道保留。帧序列与噪声定时器采用移位反馈编码。APU 572 → 554 LUT、274 → 275 FF，整机布线 4318 → 4306 Logic，空闲 CLS 20 → 30。887510 拍基线对照、定时器、混音原语、四通道与 HDMI 共五项回归通过。V3.1.21 补充验收记录已完成易失 SRAM 位流校验和 Pig 全量回读，用户确认运行正常。全局 965 个 setup、0 个 hold 违例端点，跨域时序未签核。见 [方案比较、调试记录和复现步骤](../report/apu_area_v3.1.20.md)及[双口 RAM 限制](known_failures.md)。

## 2026-12-23 · V3.1.20 HDMI 第二轮面积优化

基于上轮实板版 `0183c92`，分支 `exp/nes320-hdmi-area2`。HDMI 454 → 407 LUT，布线 Logic 4367 → 4318，空闲 CLS 25 → 20。像素域 Fmax 52.495 MHz，域内 setup / hold 均无违例。两种配置的逐拍对照、默认 HDMI、Simple2x 和帧重对齐通过。整机仍有 973 个 setup 违例端点，0 个 hold。实验位流尚待上板。见 [第二轮设计、调试和未采用组合](../report/hdmi_area_round2_v3.1.20.md)。

## 2026-12-23 · V3.1.20 HDMI 面积优化实验

独立分支 `exp/nes320-hdmi-area` 基于 `3fb858c`。HDMI 由 587 降至 454 LUT，整机布线由 4497 降至 4367 Logic，空闲 CLS 从 7 增至 25。两帧 840000 拍的三路 TMDS 及数据岛比对通过，已生成实验位流。全局 967 个 setup 违例端点，0 个 hold 违例端点。`cb9617f` 位流通过 SRAM 校验、三轮 PRG 到 CHR 板测及 Pig 全量回读，用户确认运行正常。后续面积优化先查 [HDMI 设计、调试和已排除方案](../report/hdmi_area_v3.1.20.md)。

## 2026-12-23 · V3.1.11 板载按键裁剪

已移除 4K 顶层 BTN、物理按键处理和引脚约束，默认保留 JTAG 虚拟手柄。Gowin 综合、布线和位流生成通过，Logic 4067/4608，BSRAM 10/10。回归结果见 [版本记录](../report/release_v3.1.11.md)。

## 2026-12-23 · V3.1.10 顶层配置修复

交付工程补充 Gowin 过程配置，固定顶层为 NES_TN4K。未指定顶层时 GUI 选中了 sd_controller 并报 PA2024。无命令行顶层覆盖的独立构建已完成布线和位流生成。详见[交付说明](../dist/V3.1.10/README.md)。

## 2026-12-23 · V3.1.10 交付工程兼容修复

交付副本改用 Verilog 2001 语法并明确 GUI 顶层设置。默认语言独立综合和布线通过，Logic 4191/4608，BSRAM 10/10。原交付位流保留，重建位流未上板，时序尚未签核。详见[交付说明](../dist/V3.1.10/README.md)。

## 2026-12-23 · V3.1.10 交付工程

交付目录增加 Gowin 工程、51 个引用文件和构建脚本，位流及加载工具同目录保存。工程引用与脚本检查通过，独立构建验证见 [交付说明](../dist/V3.1.10/README.md)。

## 2026-12-23 · V3.1.10 USER2 精简

USER2 固定 8 位并复用扫描寄存器同步状态。全量回归通过。Gowin 同路径对照显示加载器 FF 从 85 降至 78，整机 Logic 从 4183 增至 4191。时序未签核，尚未上板。详见 [版本记录](../report/release_v3.1.10.md)。

## 2026-12-23 · V3.1.9 正式版本

桥内移除重复读回寄存器并从状态产生请求与 ACK。Gowin 布线完成，整机 Logic 4183/4608，仍有 729 个 setup、1 个 hold 违例端点。全量仿真通过；测试位流已写入 SRAM，Mario 全量回读匹配，用户确认运行正常。详见 [版本记录](../report/release_v3.1.9.md)。

## 2026-12-22 · V3.1.1 数据访问时序审查

基线 `6083083`。详见 [CPU、PPU、APU 数据访问时序审查](../report/data_access_timing_v3.1.1.md)。三项原有专项回归通过。五组定向仿真复现 PRG 等待、帧重同步后精灵溢出残留、CHR-ROM 写保护旁路、行重复和 APU 同拍边界。未改 RTL，未重新布线或上板。下一步核对 system 与 PPU 分频相位并单独检查 ACK、缓存和 DMA 端点。

2026-12-20，实验分支 `exp/litex-hyperram-integration`，基线 `509f8e8`。

- 已选定 PHY 75 MHz、系统 37.5 MHz、器件 CK 18.75 MHz、PPU 5.357143 MHz、CPU 1.785714 MHz。
- LiteX RTL 已重新生成，配置为 latency=3、固定双倍延迟。数字模型同步调整。
- 专项数字仿真读请求到 ACK 约 1000 ns，写约 520～627 ns。器件配置寄存器及板级时序仍待核实。
- latency=7 的上次 Gowin 布线 PHY Fmax 为 93.556 MHz，系统 Fmax 26.226 MHz，时序未签核。latency=3 尚未重新综合。
- 实验改动保留在工作树，未推送。详见 [时钟方案](hyperram_simplification_clock_plan.md) 末节。

2026-12-21：完成 Gowin 网表训练旁路实验，重综合减少 15 LUT、12 REG。读写校验失败，复位释放仍需排查。该实验未合入或提交。

## 2026-12-21 · 75 MHz / latency=3 重新布线

当前 LiteX 2:1、PHY 75 MHz、系统 37.5 MHz、PPU 5.357143 MHz，固定 latency=3，关闭突发。使用独立目录 `NES_TangNano4K/NES/fpganes_4k/impl/timing75_latency3_verify_20261221_014125` 重新完成综合、布局布线和 STA，原有输出保留。

- PHY Fmax 79.829 MHz，同域最差 setup slack +0.807 ns。
- 系统 Fmax 25.609 MHz，37.5 MHz 目标未达；系统组 37 个 setup 端点，TNS −340.626 ns。系统同域最差路径为 JTAG mapper_flags 到 CHR DI，slack −12.381 ns。
- 全局 715 个 setup、9 个 hold 违例端点。系统到 PHY 最差 −2.706 ns；反向 +7.294 ns。仍有时钟关系及 TCK 约束警告。
- 逻辑 3510/4608，寄存器 2256，BSRAM 9/10。位流仅供实验，未上板，未合入正式工程。

2026-12-21：USER1、CHR 和手柄改用 PPU 时钟。联合仿真通过，布线仍有 170 个 setup、1 个 hold 违例；详见 [时钟实验](../report/litex_ppu_jtag_clock.md)。

2026-12-21：CPU 工作 RAM 和实体按键改用 PPU 时钟。系统 Fmax 54.224 MHz，PHY 78.198 MHz；全局仍有 466 个 setup 违例。见 [时钟实验](../report/litex_ppu_jtag_clock.md)。

最终完整回归通过，CPU RAM 指令读写及实体按键专项通过。

## 2026-12-21 · V3.0.0

- LiteX 75 MHz 版本归档到 dist/V3.0.0，当前分支 acpu。
- SRAM 下载校验成功，Mario 全量回读通过并放行；使用 33 位扫描回读修正。HDMI 和手柄表现待观察。
- 全局时序尚未签核。详见 dist/V3.0.0/README.md。

## 2026-12-21 · USER1 时钟扫描

- 独立加载器和 RAM 数字仿真完成，系统时钟 2～20 MHz，另测 5.357143 MHz，TCK 1 MHz。
- 捕获相位和 TDO 模型显著影响回读；未确定实板可靠频率界限。详见 [扫描脚本](../tests/run_jtag_clock_sweep.ps1)。

- USER1 外部 TCK 250 kHz 扫描完成。默认数字模型全部通过，捕获相位敏感性仍存在。复测见 [扫描脚本](../tests/run_jtag_clock_sweep.ps1)。

## 2026-12-21 · CPU HyperRAM 实板统计

- 专用访问诊断位流 SRAM 校验成功，Mario 回读通过。128 笔抽样首次就绪为 0，错过计数饱和至 255。见 [统计记录](../report/cpu_hyperram_access_probe.md)。

## 2026-12-21 · JTAG PRG 整字访问试验

- JTAG PRG 每个 32 bit 字使用一次 LiteX 请求，写入启用四个字节通道。CPU 保留字节取数和现有 32 bit PRG 缓存。CHR 路径保持原样。
- JTAG 桥握手、LiteX 数字器件模型整字与字节混合访问、USER1/CHR 联合测试、诊断裁剪及元数据测试通过。
- Gowin V1.9.11.03 完成综合、布线和位流生成，输出在 `NES/fpganes_4k/impl/jtag_word_verify_20261221_121854/`。逻辑 3650/4608，BSRAM 9/10。全局时序未签核，未上板验证。
- 原有 `nes4k_jtag_rom_reset_tb` 在修正缺失测试端口后仍于复位保持 ROM_VALID 检查失败。桥的原始版本在 reset 时清零 ROM_VALID，且未在 PRG 写入时主动清除；需另行核对复位契约。未自动提交。
- 完整 test.ps1 回归通过（退出码 0）。额外复位专项失败仍保留记录。

- 整字试验位流 SHA256 `FBDF51DC01B04C69DF0039CFF22D725427ED21449117D5C3B115859169EB21AA` 已写入 SRAM 并通过 Gowin 校验。未写 Flash。
- Balloon 加载在标称 TCK 100 kHz 下失败。PRG 前 16 字 0/16 匹配，CHR 前 16 字 16/16 匹配，USER2 为 `0x10`，无溢出或总线错误。CPU 保持暂停。物理 TCK 未测量，PRG 写入失败原因待查。

## 2026-12-21 · USER1 至 HyperRAM 联合仿真

- 使用 Balloon PRG 的 8 个字，1 MHz 和 100 kHz 下均通过 USER1、LiteX、HyperBus 数字模型及 TDO 回读检查。写 ACK 后约 174 ns 才出现首字节 DQ。
- 实板写入失败尚未解释，板级时序与硬核行为未验证。详见 [联合仿真](../report/jtag_hyperram_e2e.md)。

## 2026-12-21 · HyperRAM 独立实板测试

- 独立 BIST 数字仿真通过，覆盖整字及字节写读。
- LED 版 SRAM 写入及校验成功。JTAG 边界扫描采样得到约 0.8 Hz 慢闪，表示测试失败。
- 尚无法区分数据不匹配和超时。未写 Flash，未自动提交。当时的 LED 测试记录未入库。

## 2026-12-21 · LiteX 安全配置独立实测

- 2:1、固定延迟 7、FIFO 4、片选间隔 9 的独立 BIST 数字仿真通过。
- 修订 JTAG 保留约束后，SRAM 校验成功，USER2 三次读到通过码 `0xA5`。
- 该测试覆盖分散整字及字节写读，尚未验证 NES 集成及全容量。见 [安全配置记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.40/NES_TangNano4K/diagnostics/hyperram_bist_safe/README.md)。

## 2026-12-21 · HyperRAM 延迟对照

- 10 组配置完成数字仿真和 SRAM 实测。读写延迟 7 通过，3～6 整体延迟失败。
- 交叉测试中读 7 写 3 失败，读 3 写 7 通过。最后板上保留读 3 写 7 的诊断位流。
- 详见 [延迟对照记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.40/NES_TangNano4K/diagnostics/hyperram_latency_sweep/README.md)。

## 2026-12-21 · HyperRAM 关闭 burst 实测

- 8 组构建、数字仿真和 SRAM 校验完成。统一读写延迟 7 通过，3～6 回读不匹配。
- 读 3 写 7 通过，读 7 写 3 失败。未改器件配置寄存器，尚未确认物理最低延迟。
- 详见 [实测记录](https://github.com/stonechs/nes-porting-to-tang-nano-4K/blob/V3.1.40/NES_TangNano4K/diagnostics/hyperram_latency_sweep/README.md)。最后板上为读 3 写 7 的诊断位流。

## 2026-12-21 · 全系统读 3 写 7

- LiteX 保持 2:1、固定延迟、关闭 burst。生成器按已锁存的总线方向选择读 3、写 7，器件配置寄存器未改写。
- 更新字节、整字及 JTAG 联合仿真的方向相关数字模型。全量 test.ps1 和 balloon.NES JTAG 联合仿真通过。
- Gowin 综合、布线及位流生成完成。逻辑 3588/4608，寄存器 2329，BSRAM 9/10。PHY 目标 75 MHz、Fmax 81.063 MHz，system 目标 37.5 MHz、Fmax 57.186 MHz。全局仍有 474 个 setup、0 个 hold 违例，时序未签核。
- 全系统位流已写入易失 SRAM 并校验成功，未写 Flash。位流见 NES/fpganes_4k/impl/full_read3_write7_20261221_161302/NES/fpganes_4k/impl/pnr/fpganes_4k.fs，SHA256 A57187393606D671BB717F9206E6E655ACE97D501AFF20DAD272E06CDDA53576。
- 尚未加载游戏或验证实际游戏运行。数字模型不覆盖模拟 IO 和刷新。

- 随后通过 USER1 加载 balloon.NES，18,434 个字全量回读匹配，解除运行保持。耗时 24.669 秒，标称 TCK 1 MHz。尚未确认 HDMI 画面。日志见该构建目录的 balloon_load.log。

## 2026-12-21 · V3.0.1 合入 acpu

- 全系统 LiteX 读 3、写 7，关闭 burst，归档位流和 PC 工具至 dist/V3.0.1。
- 51 个工程文件与构建快照一致；全量仿真和 Balloon JTAG 联合仿真通过。SRAM 校验成功，Balloon 和 Pig 全量回读匹配。
- 474 个 setup、0 个 hold 违例，时序尚未签核。HDMI 画面和手柄表现尚未确认。

## 2026-12-21 · V3.0.2 640×480 DVI

- 显示 PLL 126 MHz，像素时钟 25.2 MHz，输出 800×525 总时序、60 Hz、负极性同步。Simple2x 按 2/5 相位步进读取 256 列。
- 完整 test.ps1 通过，包含行缓冲和帧同步联合仿真。Gowin 综合、布线和位流生成成功。
- 逻辑 3598/4608，寄存器 2338，BSRAM 9/10。PHY Fmax 79.585 MHz，system 62.079 MHz，像素域 41.039 MHz。
- 全局 483 个 setup、1 个 hold 违例，时序未签核。尚未上板验证。
- 位流和加载工具归档至 dist/V3.0.2。
