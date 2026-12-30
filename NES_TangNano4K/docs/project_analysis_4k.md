# Tang Nano 4K NES 工程分析

核验日期为 2026-12-14，源码基线为 `091974a`。分析范围为 `NES_TangNano4K` 的实际 Gowin 工程及其引用的 RTL。仓库根目录的 9K 工程单独保留，原有分析见 [9K 分析](../../docs/project_analysis.md)。

GitHub API 已核验 [stonechs/tang-nano-9K](https://github.com/stonechs/tang-nano-9K) 是 [hi631/tang-nano-9K](https://github.com/hi631/tang-nano-9K) 的 fork。本地仓库位于 `D:\2026work\hi631nes`，远程名分别为 `origin` 和 `upstream`。

## 1. 功能与实现范围

本工程在 GW1NSR-4C 上运行 NES CPU、PPU、APU、DMA 和卡带地址映射逻辑。HyperRAM 保存 PRG 数据，片内 BSRAM 保存 CPU 工作 RAM、CHR 和名称表。HDMI/DVI 输出视频，音频通过工程中的 HDMI 音频通路处理。PC 端通过 JTAG USER1 写入 ROM 数据和元数据。

顶层定义了 `NES_4K_TRIM`，传入核心的 mapper 编号固定为 0，容量和其他高位标志仍由加载器提供。通用 `mmu.v` 包含多种 mapper 实现，当前 4K 顶层并未开放这些编号。对其他 mapper、扩展 CHR 或更大 ROM 的支持需要分别验证地址窗口和资源，现有三个游戏的结果不能推广到所有 ROM。

## 2. 源码与工程分布

以下路径相对于 `NES_TangNano4K`。

| 路径 | 作用 |
| --- | --- |
| `NES/fpganes_4k/fpganes_4k.gprj` | 实际综合工程，器件、文件列表和约束以此为准 |
| `NES/fpganes/src/NES_TN4K.v` | 板级顶层，时钟、复位、NES、内存、JTAG、视频连接 |
| `NES/fpganes/src/{cpu,MicroCode,ppu,apu,nes,mmu}.v` | CPU 微码与执行、PPU、APU、总线与 DMA、卡带映射 |
| `NES/fpganes/src/NES4KMemoryController.v` | HyperRAM 访问、片内 RAM 和 CHR 写入窗口 |
| `NES/fpganes/src/NES4KJtagRomBridge.v` | USER1 到字节级 PRG/CHR 及元数据访问的桥接 |
| `NES/fpganes/src/{NESClockGen,FramePulseSync}.v` | PPU 分频、复位释放与帧事件同步 |
| `NES/fpganes/src/hyperram_memory_interface/` | Gowin HyperRAM 接口包装 |
| `NES/fpganes/src/gowin_*`、`hdmi+a/` | 时钟和 RAM IP 包装、TMDS 和 HDMI 数据包 |
| `NES/fpganes_4k/src/` | 板级 CST 与 SDC |
| `NES/fpganes_4k/tests/` | 定向仿真、模型、专项脚本和覆盖记录 |
| `build.ps1`、`test.ps1`、`dist/V2/` | 构建入口、专项回归入口、保留的发布位流 |

## 3. 时钟和时钟域规划

表中频率由配置和 RTL 推导，未进行引脚频率测量。

| 域 | 来源与标称频率 | 主要用途 |
| --- | --- | --- |
| 板载参考 | 27 MHz | 两组 PLL 的参考 |
| HyperRAM PHY | 27 × 50 / 9，150 MHz | 外部 HyperRAM 物理接口 |
| HyperRAM user | PHY / 2，75 MHz | IP 用户接口、请求状态机 |
| `clk_system` | user / 4，18.75 MHz | 控制、CPU RAM、CHR、JTAG 桥、PRG 缓存 |
| `clk_nes` | user / 14，约 5.357 MHz | PPU 核心，CPU 每三个 PPU 周期推进一次 |
| 名称表 | `~ppu_clk` | 下降沿访问名称表，PPU 上升沿取数 |
| 显示 | 27 MHz 像素参考，独立显示 PLL 提供串行时钟 | 视频扫描与 TMDS 串行输出 |
| JTAG TCK | 外部主机提供 | USER1 串行传输，需核查与系统域的交接 |

`NESClockGen.v` 在暂停或加载时控制 PPU 分频器，复位在 PPU 边沿同步释放。视频与 PPU 通过帧事件同步，避免长期相位漂移。名称表的两个半周期方向分别需要 setup/hold 检查。系统与 PPU 共享 75 MHz 来源，但经过不同分频逻辑，生成时钟的边沿定义应结合 SDC 检查。显示、HyperRAM 请求握手及 JTAG 交接均需单独审查时钟域边界。

## 4. RAM 地址规划与物理映射

下表地址是核心的 22 位线性字节地址，CPU/PPU 自身地址先经 `mmu.v` 转换。JTAG 桥的总线地址属于另一套地址空间。

| 核心线性地址窗口 | 容量 | 实际存储与访问 |
| --- | --- | --- |
| `0x000000` 起的 PRG 区 | 按 mapper 和容量掩码决定 | HyperRAM，32 位用户字、16 字节突发，CPU 使用本地 32 位字缓存 |
| `0x200000–0x201FFF` | 8 KiB | CHR 单端口 BSRAM，系统时钟；加载器优先于 PPU 写入 |
| `0x300000–0x3007FF` | 2 KiB | 名称表 BSRAM，PPU 下降沿访问，地址由镜像位和低 10 位组成 |
| `0x380000–0x3807FF` | 2 KiB | CPU 工作 RAM，系统时钟访问，低 11 位索引 |

CPU 的 `$0000–$1FFF` 镜像到 2 KiB 工作 RAM。PPU 的名称表镜像由 mapper 的 `vram_a10` 决定。CHR 地址是否命中本地 RAM 由 `addr_ppu[21:13]` 判断。当前 CHR 只映射 8 KiB；通用 mapper 的额外 CHR 页不能假定已具备物理存储。

HyperRAM 控制器把字节地址低 4 位分解为突发内的 32 位拍和字节通道，将地址对齐到 16 字节边界。CPU 缓存用地址标签和字节有效位判断命中。写入通过字节掩码控制。片内 RAM 的逻辑容量与 Gowin 实际分配的 BSRAM 块数不同，已记录综合资源为 9 / 10。

JTAG 总线中 `0x00000000–0x0000FFFF` 由桥接器转为 PRG 字节访问，`0x00010000–0x00011FFF` 映射到 CHR 的低 13 位，`0x00012000` 和 `0x00012004` 分别用于标志与 ROM 有效状态。另有诊断寄存器。桥接窗口大小不能直接当作 HyperRAM 的物理容量。

## 5. 关键设计思路

- **节省片内资源**：PRG 放在 HyperRAM，32 位缓存减少重复读取；CHR 加载与运行共用单端口 BSRAM，避免额外端口开销。
- **处理慢存储器延迟**：HyperRAM 请求通过握手传递，控制器处理对齐、拍号和字节选择，核心在需要时等待。
- **利用 PPU 相位**：名称表在下降沿访问，下一上升沿供 PPU 取数。CHR 写请求经系统时钟延迟提交，依赖 PPU 地址和数据在对应窗口内稳定。
- **控制加载与显示**：ROM 装载期间暂停 NES，USER1 写入 PRG、CHR 和元数据。帧事件同步用于显示与 NES 帧对齐。
- **限制功能范围**：顶层裁剪 mapper 编号，给逻辑与 BSRAM 留出空间。修改映射或写入窗口需重新检查专项仿真和资源。

## 6. 构建与工具

在仓库根目录执行以下命令。

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
```

Gowin EDA V1.9.11.03 Education 提供 `gw_sh.exe`，负责综合、布局布线、STA 和位流生成。默认路径见 `build.ps1`，可用 `-GowinShell` 指定。专项仿真需要 Verilator、Visual Studio C++ Build Tools，部分脚本使用 Python。具体调用和路径以各测试脚本为准。构建输出位于 `NES/fpganes_4K/impl/pnr/NES4K.fs`，发布位流单独保存在 `dist/V2/NES4K_V2.fs`。

## 7. 已知限制与验证状态

- 已有 V2 发布位流通过 Mario、pig、balloon 的实板观察。重新构建的位流 SHA256 不同，尚未实板验证。见 [发布记录](../dist/V2/RELEASE.md) 和 [合入验证](../report/BUILD_VERIFICATION.md)。
- 合入验证记录的逻辑资源为 4401 / 4608，BSRAM 为 9 / 10。系统时钟仍有三个 setup 违例端点，TNS 为 −2.533 ns。TCK 未约束，另有时钟关系警告。
- 本次重新运行布局布线并提取系统时钟路径。起点、终点、功能影响和验证建议见 [时序分析](../report/clk_system_timing_analysis.md)。该结果尚不能作为整机时序签核。
- 合入记录中的名称表、PPUDATA、CHR/JTAG 写入窗口和 HyperRAM 专项仿真通过。专项仿真不覆盖所有游戏和跨域情况。
- 发布位流应保持原始字节。下一次正式 RTL 修改采用 V2.0.1 起递增，先专项回归，再综合和检查时序，最后按需使用 SRAM 下载进行实板验证。
