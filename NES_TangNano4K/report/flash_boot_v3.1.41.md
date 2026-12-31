# V3.1.41 · 单个位流实现 Flash 安装与启动验证

2026-12-30，Tang Nano 4K，GW1NSR-LV4CQN48PC6/I5。见[构建及使用说明](../docs/flash_boot.md)。

## 实板

用 Gowin Programmer 向易失 SRAM 写入本版位流并校验通过。首次启动时目录为空，USER1 状态 `0x4E340004`，ROM 无效。此时原有 USER1 直载 Mario 仍能完整回读 18,434 个字并释放 CPU。通过临时装入的 6502 程序读到 JEDEC ID `85 60 16`。

在 `0x000000` 和 `0x001000` 附近发现已有数据，因此保留前 60 KiB，默认选择改放在经检查为空白的 `0x00F000` 扇区。本次所有安装均先检查整段空白，未使用 `--replace`，没有发出扇区擦除命令。每款游戏由 6502 分三批写入并逐字节校验。随后独立执行 `check`，从 Flash 加载并比对完整的 PRG、CHR、标志和有效字。

| 槽 | 游戏 | 基地址 | 6502 写后校验 | 加载 CRC | USER1 回读 |
| --- | --- | --- | ---: | --- | ---: |
| 1 | Mario | `0x010000` | 41,216 B 通过 | 通过 | 18,434 / 18,434 |
| 2 | Pig | `0x020000` | 41,216 B 通过 | 通过 | 18,434 / 18,434 |
| 3 | Balloon | `0x030000` | 41,216 B 通过 | 通过 | 18,434 / 18,434 |

三款通过后在 `0x00F000` 写入 `4E 34 4B 01` 开头的 256 字节目录页并校验。先切换到 Pig，再重新下载同一 SRAM 位流，Program and Verify 成功。未发送选槽命令，读到 `0x4E340102`，实际为槽 1、有效、空闲、无失败。暂停 CPU 回读 18,434 个字，与 Mario 原文件展开结果完全一致，随后释放 CPU。

本次验证覆盖配置后的自动加载。没有写 FPGA 配置 Flash，没有断电重启，没有人工验收画面或声音。扇区擦除仅在仿真中验证。

## 构建与资源

Gowin EDA V1.9.11.03 Education，执行 `build.ps1` 完成综合、布局布线、STA 和位流生成。下表为最终布线报告，与 [V3.1.40](jtag_sampling_v3.1.40.md) 对比。

| 资源 | V3.1.40 | V3.1.41 | 增量 |
| --- | ---: | ---: | ---: |
| Logic | 2,815 | 3,213 / 4,608 | +398 |
| LUT | 2,704 | 3,102 | +398 |
| ALU | 111 | 111 | 0 |
| FF | 1,672 | 1,789 | +117 |
| CLS | 1,964 | 2,049 / 2,304 | +85 |
| BSRAM | 9 | 9 / 10 | 0 |

综合层次统计中 `flash_boot` 为 360 LUT、117 FF，其中 `spi` 为 57 LUT、41 FF。其余逻辑包含加载状态机、CRC、桥接选择和服务接口。综合层次与布线后整机增量的统计口径不同，子模块已包含在父模块内。

| 时钟 | 目标 MHz | 布线后 Fmax MHz |
| --- | ---: | ---: |
| HDMI 像素 | 25.200 | 59.274 |
| HyperRAM 用户侧 | 75.000 | 77.957 |
| PPU | 5.357 | 10.421 |
| CPU RAM | 5.357 | 33.924 |
| OAM / TND | 10.714 | 56.250 |
| TCK | 20.000 | 375.986 |

各时钟的 Fmax 不代表全局 STA 已通过。报告仍有 342 个 setup 违例端点、0 个 hold 违例端点。USER1 实板工具设置标称 TCK 1 MHz，未测量实际频率。

## 专项回归

从 `NES_TangNano4K` 运行以下定向测试，全部通过。未执行其余整套历史回归。

~~~powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_flash_tb.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_nes4k_jtag_prg_word_tb.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_nrom_prg_start_tb.ps1
py -3.12 -B -m unittest discover -s tools/tests
py -3.12 -B -m unittest discover -s tests -p test_virtual_controller.py
~~~

- Verilator 5.055 运行启动加载器及 6502 服务程序。覆盖默认目录、槽 63、镜像、CRC 拒绝、服务位拒绝、空白目录与 JTAG 回退，以及读 ID、扇区擦除、空白检查、两页编程和故意比对失败。早期 Icarus 14 的 vvp 进程退出码为 -1073741819，正式专项采用 Verilator。
- JTAG 32 位 PRG 桥和 NROM 外存等待 0、7、30 拍启动通过。Python 加载器及镜像测试 12 项、手柄测试 5 项通过。
- 本地输出位于 `build/V3.1.41/`。仿真记录在 `logs/`，板测记录包括 `slot_*_install.log`、`slot_*_check.log`、`default.log` 和 `reboot_sram.log`。

| 实测文件 | SHA-256 |
| --- | --- |
| `impl/pnr/NES4K.fs` | `4E84C466C30A8AA236C0C5951296D5F8BD4195ED3A8CC9D7372F1A875717304F` |
| `service.bin` | `DFE6AC1E61E13B612F975D027139B1724A74BDC8DE3DA06C591A93B7E31617D4` |
