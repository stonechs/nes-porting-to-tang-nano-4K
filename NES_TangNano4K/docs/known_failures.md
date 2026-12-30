# Tang Nano 4K 已知构建问题

## 2026-12-24 · V3.1.33 · 共享 SDPB 约束和测试端口

基线 36f6dfd，Gowin V1.9.11.03 Education。运行 `powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1` 后，早期仅含 `-to [get_pins ...]` 的三条共享 RAM 输入多周期约束虽然被解析，时序报告对应的 Timing Path Constraint 却显示 `No timing paths to report!`，仍按 13.333 ns 或 6.667 ns 分析。改为显式列出三个源时钟和 SDPB 目标引脚后，实测为 40.000 ns 或 33.333 ns，配套 hold 最小余量为正。分频计数器到使能端保持单周期。修改分频或访问使能后，先核对真实采样边沿，再检查约束命中和保持时间。

最初运行 `NES/fpganes_4k/tests/run_apu_slots_tb.ps1` 报 opcode 00 得到 0000、期望 0002。测试台在追加音频和译码端口时使用了错误的位置顺序，已将共享 RAM 实例改成命名连接。见[复现与结果](../report/soc_ff_v3.1.33.md)。

## 2026-12-24 · V3.1.28 · Icarus 展开 NES 内核时无法解析前向引用

Icarus 14.0 用 `-g2012` 直接展开 NES 时报告 `Unable to bind wire/reg/memory`，涉及 prg_allow、dma_aout、AXCarry、latched_dout 等先使用后声明的符号。新增 `run_compact_hyperram_tb.ps1` 在仿真临时目录中对指定声明做唯一性检查并提前声明，保持连续赋值的驱动表达式不变。引脚和完整 CPU/DMA 测试均已通过。若后续改变相关声明，请同步检查该脚本。综合及原 Verilator 回归使用原文件。

## 2026-12-24 · V3.1.25 · 调色板共享后的读相位和时隙选择

在 V3.1.24（`1a9f0ac`）上把调色板移到主 OAM 所在 SDPB 后，使用 Gowin V1.9.11.03 Education 执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1`。沿用第 4、11 拍读时，RAM 输出到 CHR 写数据路径最差 −6.122 ns。提前到第 3、10 拍并保留镜像译码节点后，输出与地址选择的最差 setup 分别为 +5.552 和 +4.814 ns。候选 D 将属性掩码移至读端，功能对照通过，但该次布线出现两条 HyperRAM 到 JTAG 的 hold 违例，未采用。没有证据表明属性掩码本身是 hold 违例的原因。后续重布线需复查这些端点。详见[方案与数据](../report/ppu_palette_v3.1.25.md)。

## 2026-12-24 · V3.1.23 本地交付目录缺少加载器依赖

在 `123728d` 工作树根目录执行 `py -3 .\NES_TangNano4K\dist\V3.1.23\load_rom_user1.py --help`，报 `ModuleNotFoundError: No module named 'tangnano4k_d2xx_user1_scan'`。该目录还缺少直接导入的 `tangnano4k_gpio_jtag_loopback.py`。V3.1.20 与 V3.1.23 的加载脚本 SHA256 一致。此次在 V3.1.24 位流上使用依赖齐全的 V3.1.20 目录加载 Pig 并通过全量回读。后续打包需带齐两个模块并在独立目录验证。

## 2026-12-24 · V3.1.24 · GW1NSR-4C 不支持 RAM16S1，读时钟需要约束到驱动端

基于 `83ecbb3`，Gowin V1.9.11.03 Education。运行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1`。A 方案把调色板分为两组 16×6、逐位例化 RAM16S1。综合报 `RP0007: There is no SSRAM resource in current device`。同一器件无需再试这种映射。

B 方案将生成时钟约束加在共享 SDPB 的 CLKB，虽能看到目标频率，仍有 TA1132 和 50 MHz 自动时钟。C 方案改在分频寄存器 Q 建钟，读地址选择信号出现 3 个 hold 违例，最差 −0.142 ns。D/E 方案改为 75 MHz 下降沿寄存选择信号，读地址 hold 余量恢复至 5.993 ns。详见[时序与复现记录](../report/oam_tnd_v3.1.24.md)。

## 2026-12-23 · V3.1.23 · 二级 OAM 的 RAM 属性未实现预期映射

基线 `dc7e5b7`，Gowin V1.9.11.03 Education，GW1NSR-4C。用 76 项 case 加输出寄存器描述 TND 表，给 32×8 的 sprtemp 增加 `ram_style = "block"` 和下降沿读寄存器。执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1` 后虽然构建成功，`NES4K_syn_rsc.xml` 中 lookup 仍占 1 BSRAM，sprite_ram 仍为 1 BSRAM 和 289 FF（基线 281）。空闲 CLS 降到 21。保留工作树 `build/A/` 对照，改用五组组合常量和显式 SDPB 后才确认二级 OAM 进入独立物理块。详见[资源对照](../report/ppu_oam_area_v3.1.23.md)。

## 2026-12-23 · V3.1.20 · APU 混音表无法使用真双口 DP

在 `722e1be` 基础上把 `ApuLookupTable` 改成一块 16 位 DP，两口同步读 Pulse 和 TND。Gowin 仿真库通过全部 6293 组混音测试，但在 GW1NSR-LV4CQN48PC6/I5 上执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1` 时，Gowin EDA V1.9.11.03 Education 报 `ERROR (RP0011) ... there is no DP resource in current device`。当前继续采用单口 SP 加逻辑查表。若目标器件和可用原语没有变化，不再尝试相同的 DP 映射。

[测试方式与其他面积对照](../report/apu_area_v3.1.20.md)。本地失败源码与日志保存在本轮工作树 `build/A/`。


## 2026-12-24 · V3.1.31 Windows 回归启动

全量 test.ps1 首次在 NROM 仿真程序启动阶段失败。已生成的同一 exe 在干净 shell 中通过，加载 OSS CAD environment.ps1 后退出 C0000139，指向 PATH 中运行库冲突。test.ps1 改为每项测试使用独立 PowerShell 进程，避免前一项修改的 PATH 传递到后续测试。共享 PPU NROM 单独运行通过，完整回归结果见版本记录。
