# V3.1.13 Gowin HyperRAM 合入

2026-12-23，基于 V3.1.12。4K 工程使用 Gowin 生成的 HyperRAM IP，保留 LiteX 源码及独立测试供参考。当前位流尚未上板验证。

## 数据与时钟

- PLL 从 27 MHz 产生 150 MHz，连接 Gowin IP 的 memory_clk。IP 输出 75 MHz 用户时钟。PPU 使用 75 MHz / 14，约 5.357 MHz。HDMI 像素时钟仍为 25.2 MHz。
- IP 配置为 W956x8MKY、8 位物理 DQ、Burst16、初始延迟 6。配置见 `hyperram_memory_interface/hyperram_memory_interface.ipc`。
- PRG 主机桥使用 32 位数据及 4 位字节使能。JTAG 写入完整字，CPU 字节写通过字节使能更新对应通道。读取返回完整 32 位字，CPU 按字节选择并保留原有字缓存。
- IP 每次传输 16 字节。桥按 16 字节对齐，写入时屏蔽其余字，读出时锁存所选字。REQ 保持至 ACK，撤销后等待 ACK 下降。命令间隔至少 16 个用户时钟。
- CHR 继续使用片内 32 位字和四个字节通道，名称表与 CPU 工作 RAM 继续使用片内 RAM。
- 为满足 4K 容量，显式选择 Mapper 0 地址通路。此前 4K 顶层已将 mapper 编号置为 0。现在忽略 NROM 的 ROM 区写操作，并按 PRG 容量镜像地址。通用 NES 模块仍可选完整 Mapper 通路。

## 验证

- 32 位桥仿真覆盖四个字位置、四个字节使能及 ACK。字节读写、Burst16 边界和请求交接专项通过。
- CPU/DMA 联合仿真通过，包含在途复位、64 次字读、256 次 OAM 写入和读回。行为模型仅模拟 IP 用户侧，未模拟物理 DDR 波形。
- Gowin V1.9.11.03 Education 综合、布局布线和位流生成通过。逻辑 4543/4608，寄存器 2779/3612，BSRAM 10/10。
- 布线报告的用户时钟 Fmax 为 76.147 MHz，PPU 为 6.406 MHz。全局报告仍列出 1000 个 setup 违例端点、0 个 hold 违例端点。最差路径从 HyperRAM 读字寄存器到 APU 长度计数器，slack 为 −36.691 ns。尚未完成时序签核。
- 工具仍报告显示域与 NES 域的时钟关系警告，以及 JTAG 时钟识别警告。未添加路径例外。用户侧模型无法验证 Gowin IP 的实际读写时序，仍需上板验证 ROM 回读和游戏运行。

本次构建目录为 `build/gowin_ip_merge_3113_20261223/`。生成的 `NES/fpganes_4k/impl/pnr/fpganes_4k.fs` 的 SHA256 为 `4405A9B19A2553400A93B92E01178DF2DC11A00898DDE4520975488BBBF76FBC`。
