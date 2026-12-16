# V2 合入后验证

2026-12-14 在 `D:\2026work\hi631nes` 下对独立的 `NES_TangNano4K` 工程执行构建和专项回归。

## 构建

- Gowin EDA V1.9.11.03 Education 完成综合、布局布线、静态时序分析和位流生成。
- 逻辑资源 4401 / 4608，BSRAM 9 / 10。
- `clk_system` 仍有 3 个 setup 违例端点，TNS 为 -2.533 ns。报告仍包含 TCK 未约束和时钟关系警告。
- 本次生成的 `NES/fpganes_4k/impl/pnr/NES4K.fs` SHA256 为 `798B395C749458B70D6AAA1C7E6591F05E89AEBDE463DDC6D8F62E827BC2AA7E`。
- 原发布位流 `dist/V2/NES4K_V2.fs` SHA256 为 `37C2DDCBF3CF96E492800F263C1886F43A8F96FB1FEF03C38939943DF20804FC`。重新构建的位流与原发布位流字节不同，尚未对新位流进行实板验证。

## 仿真

`test.ps1` 退出码为 0。名称表测试覆盖 2048 次写入，PPUDATA 测试覆盖 14 个启动偏移，CHR/JTAG 写入窗口测试及 HyperRAM CPU burst、本地 CHR/VRAM 测试均通过。

## 2026-12-15 V2.0.6 CHR BSRAM 多周期约束

- `NES4KMemoryController` 在 `clk_system` 第一次采到 PPU CHR 写请求时置 pending，下一采样边沿推进 delay，第三次采样边沿才提交写入。`chr_write_window_tb` 覆盖多个相位，并检查提交发生在该 PPU 周期内。
- `run_chr_write_window_tb.ps1` 通过（Verilator 5.055 devel、VS C++ Build Tools 2022 17.14.45）。测试在多个相位验证第三个采样边沿提交、JTAG 写立即生效且优先。测试台在请求期间保持地址/数据不变；真实 PPU RTL 的完整地址/数据稳定性仍未由该测试直接覆盖。
- 在 SDC 中只对 `clk_nes_ppu` 启动、到 CHR BSRAM `DI[*]` 的路径加入 setup 3 / hold 2 多周期约束；没有对整个 PPU、系统或 HyperRAM 时钟域设 false path。
- Gowin EDA V1.9.11.03 Education 构建成功。Timing Exceptions Report 确认目标约束命中：sprite 坐标寄存器到 CHR BSRAM DI 的路径 slack 为 +63.335 ns；约束前独立探针报告的同一路径 slack 为 −36.499 ns。
- 本次全局摘要为 990 setup、19 hold 违例端点。与 V2.0.5 的 978 / 16 不作直接数量归因：新旧报告来自不同布局布线结果；其他跨域路径仍需逐类核实。TCK 未创建时钟、`clk27M` 与 `clk_nes_ppu` 关系无法计算、`clk27M_d` generic routing 警告仍在，未完成时序签核。
- 候选位流 `dist/V2.0.6/NES4K_V2.0.6.fs` SHA256：`2F18BC69230332900A46155960C12AA1F864C8C0893C01634963A295E722936C`。未进行实板验证；V2.0.5 及此前交付包未覆盖。

## 2026-12-15 V2.0.7 CPURAM DI 路径例外

- 按当前 CPURAM 读写使能互斥假设，只对 `clk_nes_ppu` 启动到 `memory/cpuram/sp_inst_0/DI[*]` 加窄范围 false path；其他 PPU→系统、HyperRAM→PPU、系统→名称表 RAM 路径仍保留时序分析。Gowin 报告的 timing exception 列表显示该约束为 Actived。
- SDC 增加全局 setup/hold 前 50 条路径报告。Gowin EDA V1.9.11.03 Education 构建成功。
- 全局摘要由 V2.0.6 的 990/19 变为本次 985/19。由于重新布局布线，不能把 5 个 setup 端点减少全部归因于该例外。
- 探针报告最差 setup 路径为 `jtag_rom_bridge/mapper_flags_9_s0/Q` → `memory/ppuram/sp_inst_0/DI[2]`，跨 `clk_system` 上升沿到名称表 RAM 下降沿，slack −29.493 ns；其次包括 HyperRAM 用户时钟到 PPU APU 状态路径、PPU 到 joypad 系统时钟寄存器路径。最差 hold 仍是系统时钟到 TCK 状态采样路径，slack −1.184 ns。
- TCK 未创建时钟、`clk27M` 与 `clk_nes_ppu` 关系无法计算、`clk27M_d` generic routing 警告仍在，未完成时序签核。
- 候选位流 `dist/V2.0.7/NES4K_V2.0.7.fs` SHA256：`2686F27E71F81B97FBD79EC1CD44E023D2503970879323C7F71AEB5A9B6C3F9D`。

构建阶段未写入 FPGA；后续实板操作记录见下节。原 V2 发布位流的实板验证记录见 `dist/V2/RELEASE.md`。

## 2026-12-16 V2.0.7 SRAM 下载与 Mario USER1 加载

- Gowin Programmer 对 Tang Nano 4K / GW1NSR-4C 执行 SRAM Program and Verify 成功，User Code `0x0000FAE7`；只写易失 SRAM，未写 Flash。
- `roms/mario.payload.bin` 经 USER1 加载，18,434 个 32 位字全量回读一致。原始 ROM 与载荷已复制到本项目 `roms/`；原始文件 SHA256 `0B361F4C5992D4C0741BAA9739A41A3D3EFFEF276456B0922D9A0DE2AAF7A837`，载荷 SHA256 `6B34AFB4F1DCDE93B1A49DCC67A0C10D1D38F66137C104EF1460A47F0582CEDB`。
- 用户正在检查最后几列画面，视觉结果待反馈。

## 2026-12-15 虚拟手柄开发验证

- 新增 USER1 `0x07` 按键状态命令和 NES 手柄串行端口模块，PC 工具按按键状态变化发送完整位图。
- Python 单元测试 5 项通过。JTAG `0x07` + joypad 仿真通过，覆盖状态寄存器更新、无 ROM Wishbone 周期、读操作期间快照稳定、下一轮锁存更新及 A/B/Select/Start/上/下/左/右位序。
- `test.ps1` 完整专项回归通过，包含名称表、PPUDATA、CHR/JTAG 写入窗口和 HyperRAM。
- Gowin EDA V1.9.11.03 Education 综合、布局布线、STA 和位流生成成功。逻辑资源 4441 / 4608，CLS 2293 / 2304，BSRAM 9 / 10。
- STA 中 `clk_system` 本次没有 setup 违例端点。报告显示 `clk_hyperram_user` setup TNS 为 −273.823 ns，186 个违例端点，报告最大频率 64.433 MHz，低于 75 MHz 目标。TCK 未约束和时钟关系警告仍在。此结果未完成时序签核。
- 新生成的 `NES/fpganes_4k/impl/pnr/NES4K.fs` SHA256 为 `F62AC8556ED79CF805C8352D67B6ECA9CB74F2FD85338EB9BAF29CF8C97F23A7`。正式发布位流 `dist/V2/NES4K_V2.fs` 保持原 SHA256 `37C2DDCBF3CF96E492800F263C1886F43A8F96FB1FEF03C38939943DF20804FC`。
- 本次未将新位流下载到 FPGA。新位流和键盘控制仍需实板验证。

## 2026-12-15 V2.0.1 虚拟手柄实板验证及交付

- 将本次构建位流下载到 Tang Nano 4K 的易失 SRAM，Gowin Programmer `SRAM Program and Verify` 成功，User Code `0x0000C5CA`。未写 Flash。
- 加载 `pig.NES` 后 USER1 全量回读 18,434 个 32 位字通过。用户确认虚拟手柄控制正常。
- 切换 Mario 时，首次 USER1 写入遇到 `OVERFLOW, BUSY`，重下同一 SRAM 位流后 Mario 载荷写入和 18,434 字全量回读通过。ROM 加载时间 4.493 秒。当前板上为 V2.0.1 + Mario；用户尚未确认 Mario 画面行为。
- 交付件集中于 `dist/V2.0.1/`：位流、`virtual_controller.py`、`load_rom_user1.py` 及其两个 D2XX/JTAG 依赖模块和使用说明。旧 V2 发布位流未修改。
- V2.0.1 位流 SHA256：`F62AC8556ED79CF805C8352D67B6ECA9CB74F2FD85338EB9BAF29CF8C97F23A7`。
- ROM 加载记录：`work/virtual_controller_board_test/pig_user1_load.log`、`mario_user1_load_recovered.log`。上述 `.bin` 是 USER1 专用 ROM 载荷，不是标准 `.NES` 文件。
- 实板按键结果来自用户对 pig.NES 的确认；本次没有逐键采集诊断。STA 仍有 `clk_hyperram_user` 汇总负 slack，具体路径尚未确认，未完成时序签核。

## 2026-12-15 V2.0.2 Simple2x 行尾映射修正

- 修正 `Simple2x` 行缓冲写端从 `offs=0` 开始，并只允许偏移 0–255 写入，使源像素列 0–255 与读端地址一一对应。旧 HQ2x 实现保持原样。
- 定向 `run_simple2x_scaler_tb.ps1` 通过：检查源列 0–255 逐像素写入地址、写端在偏移 256 停止，以及 720 个输出列映射单调。
- `test.ps1` 专项回归通过；Python 虚拟手柄单测及虚拟手柄、名称表、PPUDATA、CHR/JTAG 窗口、HyperRAM 测试均通过。
- `build.ps1` 使用 Gowin EDA V1.9.11.03 Education 构建成功，完成综合、布局布线、STA 和位流生成。资源：逻辑 4486 / 4608，CLS 2300 / 2304，BSRAM 9 / 10。
- STA 总览列出 1122 个 setup 及 9 个 hold 违例端点；仍有 TCK 未约束、时钟关系无法计算和 `clk27M_d` generic routing 警告。本次按当前任务范围未处理时序，未完成时序签核。
- 构建位流 SHA256：`900D7C9A058689B70EFBC4263E23A4D4104384B109F665AD0B1F711737E89775`，候选交付位于 `dist/V2.0.2/`。V2.0.1 位流 SHA256 仍为 `F62AC8556ED79CF805C8352D67B6ECA9CB74F2FD85338EB9BAF29CF8C97F23A7`。
- 本次未将 V2.0.2 位流下载到 FPGA，板级画面效果尚未验证。

## 2026-12-15 V2.0.3 运行时诊断裁剪

- 4K 顶层将 `NES4KJtagRomBridge.ENABLE_DIAGNOSTICS` 设为 0，关闭 USER1 `0x12008`–`0x1201c` 的 HyperRAM 访问统计和 CPU/PPU 运行时诊断读回。`0x12000` mapper flags、`0x12004` ROM-valid 元数据以及 ROM/JTAG 虚拟手柄通路保留。桥接模块参数默认仍为 1，供旧诊断读回测试和调试配置使用。
- Verilator debug-trim 单测通过：关闭配置拒绝诊断地址、mapper/ROM-valid 访问成功；另一个默认配置单测验证原诊断读回功能仍可用。
- `test.ps1` 完整专项回归通过，包括 Python 单测、虚拟手柄、debug-trim、新增的名称表、PPUDATA、CHR/JTAG 和 HyperRAM 测试。
- `build.ps1` 使用 Gowin EDA V1.9.11.03 Education 完成综合、布局布线、STA 和位流生成。
- 与 V2.0.2 构建比较：逻辑资源 4486 → 4378 / 4608（减少 108）；CLS 2300 → 2295 / 2304（减少 5）；BSRAM 保持 9 / 10。CLS 使用率仍约 99.6%。
- Gowin STA 全局总览的 setup 违例端点 1122 → 1118（减少 4），hold 违例端点 9 → 7（减少 2）。时钟级 TNS 表仅在 `clk_hyperram_user` 列出 setup TNS −0.103 ns、1 个端点；其他已列时钟均为 0。全局端点计数与具名时钟表不一致，报告仍含 TCK 未约束、PPU/像素时钟关系无法计算及 `clk27M_d` generic routing 警告，不能视为时序签核。
- V2.0.3 位流 SHA256：`DA0276C503E29D20A051CAC57BD834AC402B763E5C76110756B3DBE4D10DD360`，候选包位于 `dist/V2.0.3/`。V2.0.2 交付位流未覆盖，哈希仍为 `900D7C9A058689B70EFBC4263E23A4D4104384B109F665AD0B1F711737E89775`。
- 本次没有下载 FPGA；诊断关闭模式和画面结果尚未上板确认。

## 2026-12-15 V2.0.5 其余 NES/PPU 诊断宏隔离

- 对照 V2.0.4 后，将 NES 内残留的 OAM DMA 时序/数据捕获、HyperRAM 核心读探针、blargg `$F8` 结果和 PPUMASK/PPU 状态采集，以及 PPU 帧级 sprite 统计和诊断状态输出统一纳入 `NES_4K_ENABLE_DIAGNOSTICS`。宏关闭时这些接口输出常量零；sprite-0 hit 与 overflow 的实际 PPU 功能保持不变。相关 PPU 专项仿真显式定义诊断宏，集成 testbench 则在宏关闭模式检查诊断输出为零。
- `NES_TangNano4K/test.ps1` 完整专项回归通过。HyperRAM/OAM DMA 集成仿真在宏关闭、宏开启两种配置均通过，均完成 256 个 CPU 采样字节、256 次 OAM 写入和 PPU 读取；宏关闭模式额外检查探针和统计输出为零。
- 默认宏关闭的 Gowin EDA V1.9.11.03 Education 构建通过。与 V2.0.4 相比资源无变化：Logic 4068 / 4608（3813 LUT、255 ALU）、寄存器 2628 / 3612（2624 逻辑 FF、4 I/O FF）、CLS 2268 / 2304、BSRAM 9 / 10。综合阶段为 Logic 4023（3801 LUT、222 ALU）、FF 2613。
- 本次资源未继续下降：宏隔离前，默认顶层不消费这些诊断输出，综合器已经优化掉对应统计/探针逻辑。V2.0.5 的改动让 RTL 本身明确不编译纯诊断采集，避免依赖综合器死逻辑消除；其价值是源级隔离，非新增资源节省。
- STA 总览仍为 978 个 setup、16 个 hold 违例端点；逐时钟 TNS 行均为 0 / 0 endpoints，与全局统计不一致。TCK 未创建时钟、`clk27M` 与 `clk_nes_ppu` 关系无法计算及 `clk27M_d` generic routing 警告仍在，不能视为时序签核通过。
- 候选位流位于 `dist/V2.0.5/NES4K_V2.0.5.fs`，SHA256 `3821A417CE4079A8D4C10FA24C6B4773A9EDF7C82AF229BBE1ECC1132FF73951`。未下载 FPGA，尚未实板验证；V2.0.4 及之前交付包均未覆盖。

## 2026-12-15 V2.0.4 调试统计宏隔离

- 源码对比：仓库根目录的上游基础 `NES/fpganes/src/nes.v` 没有本工程的每帧 CPU commit、HyperRAM wait、DMA pause 统计和 HyperRAM 请求探针；原 Hi631 4K 开发工程已有这些观测逻辑，但未用宏隔离。V2.0.4 将其与 USER1 运行时 CPU/PPU/HyperRAM 快照、访问计数器及 HDMI 诊断显示统一置于 `NES_4K_ENABLE_DIAGNOSTICS` 下。默认不定义该宏，统计输出接常量 0；定义宏可恢复诊断功能。NES CPU/PPU/HyperRAM 正常功能通路未改。
- `test.ps1` 完整专项回归通过。另以 `-EnableDiagnostics` 编译并运行 HyperRAM/OAM DMA 集成仿真，256 字节 CPU 采样检查通过，证明宏开启路径可用。
- 默认关闭宏的 Gowin EDA V1.9.11.03 Education 构建通过，完成综合、布局布线、STA 和位流生成。资源为逻辑 4068 / 4608、寄存器 2628 / 3612、CLS 2268 / 2304、BSRAM 9 / 10。相对 V2.0.3 的逻辑 4378、CLS 2295，分别减少 310 和 27。
- STA 全局总览为 978 个 setup、16 个 hold 违例端点；相对 V2.0.3 的 1118 / 7，setup 少 140、hold 多 9。逐时钟 TNS/端点行与全局总览计数不一致，报告仍提示 TCK 未创建时钟以及 `clk27M` 与 `clk_nes_ppu` 时钟关系无法计算，不能据此认定时序签核通过。
- 候选包位于 `dist/V2.0.4/`，位流 SHA256 为 `7F7C9BEC710F24927DC20F8795F7B612119F0B55BDAB5F15789E25340B2C365E`。本次未下载 FPGA，画面与运行状态尚未实板验证；V2.0.1 及此前版本包未覆盖。
