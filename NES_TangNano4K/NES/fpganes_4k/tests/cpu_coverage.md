# CPU 仿真回归覆盖

统一入口：

```powershell
powershell -ExecutionPolicy Bypass -File Hi631/NES/fpganes_4k/tests/run_cpu_regression.ps1
```

## 用例

| 用例 | 覆盖 | 通过条件 |
| --- | --- | --- |
| `nestest_cpu_tb.sv` | 运行 Kevin Horton 的 nestest 自动测试模式；逐条对比参考日志中的 PC、A、X、Y、P、SP；记录指令编码覆盖 | 5,003 条参考轨迹逐项一致；ROM 自检 `$0002/$0003` 均为 0；当前执行轨迹包含 149/151 种官方 opcode 编码 |
| `cpu_stress_tb.sv` | CPU 执行 RAM 填充与校验循环；外部访问插入 0–7 周期随机等待；检查等待期间总线地址、数据和读写方向稳定 | 2,048 字节写入并读回一致，等待协议断言通过 |
| `nes4k_hyperram_dma_integration_tb.sv` | 实际 NES/CPU、NES4KMemoryController 和 Burst16 行为级 HyperRAM 模型；PRG 读取、CPU word cache、DMA 读取、256 字节 OAM 写入及 CPU `$2004` 读回；含 DMA 进行中复位取消后重启 | DMA 64 个 HyperRAM 字读取；256 字节 OAM 写入、PPU 读回和 CPU 采样全部匹配；通过 RAM 标记值及 DMA 总线释放检查 |

## 最近一次结果

- nestest：PASS，5,003 条寄存器/PC 参考轨迹一致，ROM 自检结果为 0；轨迹执行了 149/151 种 opcode 编码。其后的未文档化 opcode 测试不在该轨迹范围内。
- CPU 等待压力：PASS，2,048 字节写入和校验读取成功；插入等待 189,969 个周期，最大单次等待 7 周期；外部总线稳定断言通过。
- NES/HyperRAM/DMA 集成：PASS，完整 CPU/DMA 测试 ROM 模式；测试台先取消一次在途 DMA 请求，再重新启动并完成全套校验。第二次运行报告 1,099 个控制器请求、64 个 HyperRAM word reads、256 个 OAM writes、256 个 PPU OAM reads、256 个 CPU `$2004` samples，以及 3,422 个 `clk_21` 等待 tick。模型没有包括 Gowin HyperRAM PHY 的校准和电气时序。
- 三项统一回归再次运行全部通过，总耗时 101.1 秒（nestest 32.8 秒、CPU stress 31.7 秒、整机集成 36.1 秒）。生成 C++ 有 3 条 MSVC C4804 `bool` 取反警告；仿真退出码为 0。集成请求轨迹保存在 `Hi631/dist/diagnostics/v1.0.96_cpu_request_trace/integration_synthetic_trace.csv`。
- 以上是 Verilator RTL 仿真结果，不是 Gowin 综合、真实 HyperRAM 芯片验证或上板结果。该次工作未修改 CPU/生产 RTL。

测试 ROM 文件及其来源、提交号、散列值和许可说明见 `roms/nestest/README.md`。
