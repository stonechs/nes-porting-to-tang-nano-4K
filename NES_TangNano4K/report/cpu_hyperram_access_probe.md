# CPU HyperRAM 访问统计

2026-12-21，acpu 分支，V3.0.0 基础上的诊断构建。

## 实板结果

在 Tang Nano 4K 上通过 SRAM Program and Verify 下载诊断位流，加载 Mario 并完成全量回读。两次 USER1 读取结果一致。

| 指标 | 结果 |
|---|---:|
| 已抽样请求 | 128 |
| 首次采样机会已就绪 | 0 |
| 首次就绪比例 | 0% |
| 错过机会计数 | 255，已饱和 |
| ACK 年龄最小 / 最大 | 8 / 8 个 PPU 时钟 |
| ACK 年龄累加 | 1024 |

PPU 周期约 186.667 ns，8 拍约 1493 ns。年龄在 PPU 域计数，包含采样量化，不能作为 HyperRAM 引脚上的精确延迟。错过机会计数为 8 位饱和值，无法从 255 得到精确总数。

每 8 笔 CPU 自有外部访问抽样一笔，最多 128 笔。统计包含 CPU 外部读写，排除 DMA 和本地 RAM；抽样可能受访问模式影响。首次就绪由 CPU 的名义提交机会判断。

## 构建

仅定义 `NES_4K_ENABLE_ACCESS_PROBE`，保留其他运行时诊断关闭。普通构建默认关闭。诊断位流在 `NES/fpganes_4k/impl/access_probe_20261221/NES/fpganes_4k/impl/pnr/fpganes_4k.fs`，SHA256 为 `6D7E1759FAE40030B88121D8BF6CDD029C901D62136CD23046091D76D5BF780D`。构建时在独立项目副本的顶层文件前加入宏定义。

Logic 3677/4608，CLS 2211/2304，BSRAM 9/10。全回归通过，专用宏开关的桥接模块检查通过。该位流仅供诊断，未覆盖 V3.0.0 发布件。

## 读取

关闭虚拟手柄工具后，从项目根目录运行

```powershell
py -3 .\NES_TangNano4K\tools\read_access_probe.py --channel 0
```
