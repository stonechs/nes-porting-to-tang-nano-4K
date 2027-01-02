# Tang Nano 4K NES 验证报告

按模块查阅各版本的实测结果和调试过程。各报告的仿真、布线和实板结论只适用于文中记录的版本与配置。

[工程说明](../README.md) · [项目状态](../docs/project_status.md) · [已知问题](../docs/known_failures.md)

## 整机验证与版本记录

- [V3.1.55 双击保持方向、三击换向与 3 秒长按](pad_gestures_v3.1.55.md)
- [V3.1.54 板载手柄手势与 A+B 删除确认](pad_gestures_v3.1.54.md)
- [V3.1.53 板载菜单按键与虚拟手柄](menu_keys_v3.1.53.md)
- [V3.1.52 6502 共享 BDD 微码、整机资源与回归](microcode_bdd_v3.1.52.md)
- [V3.1.51 USER1 配置写入优化与资源对比](jtag_meta_v3.1.51.md)
- [V3.1.50 USER1 线性地址、回归与资源变化](jtag_linear_v3.1.50.md)
- [V3.1.49 Mapper 2、MMC1 与多槽启动](mapper_v3.1.49.md)
- [V3.1.48 板载按键复位返回菜单](flash_boot_v3.1.48.md)
- [V3.1.47 自动分配空槽与菜单、PC 删除实测](flash_boot_v3.1.47.md)
- [V3.1.46 新槽头与三个游戏的实板迁移](flash_boot_v3.1.46.md)
- [V3.1.45 6502 游戏菜单与实板验证](flash_boot_v3.1.45.md)
- [V3.1.44 SPI 与 JTAG 解耦及资源对比](flash_boot_v3.1.44.md)
- [V3.1.43 去除软件 CRC 与 Flash 逻辑分解](flash_boot_v3.1.43.md)
- [V3.1.42 6502 从第 10 块 BSRAM 启动](flash_boot_v3.1.42.md)
- [V3.1.41 单个位流实现 Flash 安装与启动](flash_boot_v3.1.41.md)
- [V2 合入后验证](BUILD_VERIFICATION.md)
- [V3.1.8 正式版本](release_v3.1.8.md)
- [V3.1.9 正式版本](release_v3.1.9.md)
- [V3.1.10 USER2 状态扫描精简](release_v3.1.10.md)
- [V3.1.11 板载按键裁剪](release_v3.1.11.md)
- [V3.1.29 整机资源优化与验证](area_v3.1.29.md)
- [V3.1.33 整机 FF 优化](soc_ff_v3.1.33.md)
- [V3.1.37 各模块 ALU 优化](alu_v3.1.37.md)

## 时钟与数据访问时序

- [Tang Nano 4K 的 clk_system 时序分析](clk_system_timing_analysis.md)
- [clk_system 建立时间路径原始报告](clk_system_setup_paths.txt)
- [USER1 与 CHR 使用 PPU 时钟](litex_ppu_jtag_clock.md)
- [V3.1.1 CPU、PPU、APU 数据访问时序审查](data_access_timing_v3.1.1.md)
- [V3.1.2 候选修复记录](timing_fixes_v3.1.2.md)

## CPU、HyperRAM 与启动诊断

- [LiteX HyperRAM 2:1 独立 RTL 仿真](litex_hyperram_rtl_sim.md)
- [CPU HyperRAM 访问统计](cpu_hyperram_access_probe.md)
- [V3.1.6 CPU 程序计数器面积优化](cpu_pc_area_v3.1.6.md)
- [V3.1.12 总线声明修复](width_fix_v3.1.12.md)
- [V3.1.13 Gowin HyperRAM 合入](gowin_hyperram_v3.1.13.md)
- [V3.1.14 APU 关闭诊断](apu_off_v3.1.14.md)
- [V3.1.15 Mapper 恢复诊断](mapper_restore_v3.1.15.md)
- [V3.1.16 OAM DMA 黑屏诊断](dma_parity_fix_v3.1.16.md)
- [V3.1.17 恢复 APU](apu_restore_v3.1.17.md)
- [V3.1.18 黑屏排查](black_screen_ack_v3.1.18.md)
- [V3.1.19 黑屏修复](black_screen_nrom_v3.1.19.md)
- [V3.1.20 · NROM HyperRAM 适配层](hyperram_v3.1.20.md)
- [V3.1.28 · 4K NES 单字 HyperRAM 控制器](compact_hyperram_v3.1.28.md)
- [V3.1.31 CPU 微码联合 LUT](microcode_joint_v3.1.31.md)
- [V3.1.32 6502 控制字共享优化](cpu_area_v3.1.32.md)
- [V3.1.39 6502 微码与加减法优化](cpu_area_v3.1.39.md)

## JTAG、加载器与串口

- [USER1 到 HyperRAM 联合仿真](jtag_hyperram_e2e.md)
- [V3.1.3 UART 裁剪](uart_trim_v3.1.3.md)
- [V3.1.5 JTAG CHR 整字访问与地址精简](jtag_chr_word_v3.1.5.md)
- [V3.1.7 JTAG ROM 桥透传](jtag_rom_passthrough_v3.1.7.md)
- [V3.1.9 JTAG 读回透传](jtag_read_passthrough_v3.1.9.md)
- [V3.1.30 JTAG 地址恢复与 HDMI 音频分频](jtag_hdmi_lfsr_v3.1.30.md)
- [V3.1.40 USER1 两级采样与主线验证](jtag_sampling_v3.1.40.md)

## HDMI、PPU 与 APU

- [V3.0.3 HDMI-a 接入](hdmi_ecp5_v3.0.3.md)
- [V3.0.4 DMC 裁剪](dmc_trim_v3.0.4.md)
- [APU 定时器修正 V3.1.1](apu_timer_fix_v3.1.1.md)
- [V3.1.5 PPU / APU 面积优化试验](ppu_apu_area_v3.1.5.md)
- [V3.1.20 HDMI 编码和封包优化记录](hdmi_area_v3.1.20.md)
- [V3.1.20 HDMI 第二轮面积优化](hdmi_area_round2_v3.1.20.md)
- [V3.1.21 APU 板测验收与 V3.1.20 面积优化记录](apu_area_v3.1.20.md)
- [V3.1.22 双 Pulse 扫频复用](pulse_sweep_v3.1.22.md)
- [V3.1.23 · PPU 二级 OAM 与四通道混音表](ppu_oam_area_v3.1.23.md)
- [V3.1.24 · 二级 OAM 与 APU 混音表共用一块 BSRAM](oam_tnd_v3.1.24.md)
- [V3.1.25 · 主 OAM 与调色板共用 BSRAM](ppu_palette_v3.1.25.md)
- [V3.1.26 精灵与显示资源优化](sprite_video_v3.1.26.md)
- [V3.1.27 精灵图案移位复用](sprite_shift_v3.1.27.md)
