# LiteX HyperRAM 延迟对照实测

2026-12-21，acpu 实验分支。独立 HyperRAM BIST，无 NES、无 LED。通过 JTAG USER2 读取状态。每组 SRAM 位流使用不同的随机种子，整字写入后还写入互补数据并分别回读。HyperRAM 保留旧数据也无法仅凭一次旧值通过两轮比对。

## 同一读写延迟

| latency | burst | 实板结果 |
|---:|---|---|
| 7 | 开 | 通过 |
| 3 | 开 | 首个整字回读不匹配 |
| 4 | 开 | 首个整字回读不匹配 |
| 5 | 开 | 首个整字回读不匹配 |
| 6 | 开 | 首个整字回读不匹配 |
| 3 | 关 | 首个整字回读不匹配 |
| 7 | 关 | 通过 |

其余条件为 2:1、75 MHz PHY 时钟、37.5 MHz 用户接口、固定延迟模式、FIFO 4、`cs_high_cycles=9`。状态 `0xA5` 表示通过，`0xE0` 表示首个整字回读不匹配。

## 读写延迟交叉验证

控制器在事务开始前根据已锁存的读写方向选择延迟，器件配置未改动。

| 读 latency | 写 latency | burst | 实板结果 |
|---:|---:|---|---|
| 7 | 7 | 开 | 通过 |
| 7 | 3 | 开 | 首个整字回读不匹配 |
| 3 | 7 | 开 | 通过 |

结果表明，将写延迟从 7 缩至 3 会导致当前配置写读比对失败。读延迟设为 3、写延迟保留 7 时，本测试通过。读路径等待 RWDS 的机制可能解释这一差异，尚未测量引脚波形或读取器件配置寄存器。建议先保持读写均为 7，随后核对器件 CR0 与实际 HyperBus 时序。

所有 10 个配置均完成综合、布线、数字模型仿真和 SRAM 校验。未写 Flash。最后板上是读 3、写 7 的诊断位流，连续三次读到通过码。全容量、NES 集成和长期压力测试尚未验证。

## 复现

```powershell
py -3 .\NES_TangNano4K\diagnostics\hyperram_latency_sweep\run_sweep.py
py -3 .\NES_TangNano4K\diagnostics\hyperram_latency_sweep\build_cross.py
```

上述命令仅构建和仿真。需写入 SRAM 时，使用新生成且尚未下载的清单

```powershell
py -3 .\NES_TangNano4K\diagnostics\hyperram_latency_sweep\run_sweep.py --program --resume <results.json>
```

脚本拒绝重复下载已尝试的清单。种子、位流哈希和结果见 [结果清单](results_20261221.json)。详细构建和下载日志在各次 `build` 目录。

## 关闭 burst 的最小延迟实测

同一时钟和器件配置下关闭 burst，分别测试统一延迟和读写分离延迟。每组使用不同种子，写入整字和互补数据后回读，并校验 SRAM 位流。

| 读 latency | 写 latency | 实板结果 |
|---:|---:|---|
| 7 | 7 | 通过 |
| 3 | 3 | 首个整字回读不匹配 |
| 4 | 4 | 首个整字回读不匹配 |
| 5 | 5 | 首个整字回读不匹配 |
| 6 | 6 | 首个整字回读不匹配 |
| 7 | 3 | 首个整字回读不匹配 |
| 3 | 7 | 通过 |

统一读写延迟中，当前器件配置下最低通过值为 7。读写分离时，控制器读延迟设为 3、写延迟保留 7 的测试通过。此结果未验证更低写延迟与读写分离的所有组合，也没有测量物理访问延迟。测试未改写 HyperRAM 配置寄存器，不能据此确定器件支持的最低延迟。最后板上为读 3、写 7 的诊断位流，未写 Flash。

种子、哈希和结果见 [无突发实测清单](results_no_burst_20261221.json)。共 8 组完成综合、布线、数字仿真和 SRAM 校验。失败项为实板数据比对失败。

复现构建和仿真

```powershell
py -3 .\NES_TangNano4K\diagnostics\hyperram_latency_sweep\run_no_burst.py
py -3 .\NES_TangNano4K\diagnostics\hyperram_latency_sweep\build_cross.py --no-burst
```

需要实板验证时，分别对新生成的清单使用前述 `--program --resume` 命令。
