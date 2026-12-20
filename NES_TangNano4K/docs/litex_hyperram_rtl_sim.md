# LiteX HyperRAM 2:1 独立 RTL 仿真

2026-12-20。基于本地 LiteX HyperRAM x8、Wishbone 32 位，关闭突发和 CSR，固定延迟模式。正式 NES RTL 和发布位流未修改。

## 方法

使用 Migen 仿真 LiteX 的 RTL 逻辑，提供 sys 和 sys2x 两个时钟，频率比 1:2。理想数字器件模型从引脚侧采集命令地址和写数据，按 RWDS 掩码更新存储，读时产生 DQ/RWDS。测试覆盖随机数据、地址、单字节及组合掩码。写 ACK 与引脚写完的时刻不同，模型持续运行以完成事务。

对照使用原版四个 FIFO 深度 4，以及仅将 TX/RX 同步 FIFO 改为深度 2 的内存副本。两个跨域 FIFO 保持深度 4。另行验证四个 FIFO 均为 2 的展开。

## 首轮结果

每种配置完成 23 次写入和 23 次回读，10 组共 230 次写入、230 次回读。全部通过。ACK 周期从测试主机发起请求计到检测到 ACK，单位为 sys 周期。

| 固定 latency | 同步 FIFO 4 读 / 写 ACK | 同步 FIFO 2 读 / 写 ACK |
| --- | --- | --- |
| 3 | 31 / 17 | 32 / 18 |
| 4 | 35 / 21 | 36 / 22 |
| 5 | 39 / 25 | 40 / 26 |
| 6 | 43 / 29 | 44 / 30 |
| 7 | 47 / 33 | 48 / 34 |

原版在本测试中的读 ACK 为 31–47 sys 周期。若 sys 为 75 MHz，对应约 413–627 ns。CPU 若为 18.75 MHz，约为 7.75–11.75 个 CPU 周期。同步 FIFO 深度 2 增加 1 个 sys 周期。

四个 FIFO 全改为 2 时，现有 LiteX 异步 FIFO 在展开阶段触发 `assert depth >= 4`。需要修改跨域 FIFO 实现并单独验证，才能进一步评估深度 2 的跨域方案。

## 紧间隔访问

在 ACK 后撤销请求，随后尽早发起下一笔。增加全部地址的逆序回读以检查地址混叠。4 组共完成 184 次读、92 次写，均通过。

| 同步 FIFO / latency | 读 ACK（sys 拍） | 写 ACK（sys 拍） |
| --- | --- | --- |
| 4 / 3 | 44–45 | 17–30 |
| 2 / 3 | 44 | 18–30 |
| 4 / 7 | 60–61 | 33–46 |
| 2 / 7 | 60 | 34–46 |

连续访问会等待前一笔事务结束。所测最大读 ACK 为 61 sys 拍，75 MHz 下约 813 ns。此值仅为本次测试观测最大值。

## 复现

从仓库根目录执行，示例如下。

```powershell
.\3party\evaluation\build\venv\Scripts\python.exe .\NES_TangNano4K\tools\sim_litex_hyperram.py --depth 4 --latency 3
.\3party\evaluation\build\venv\Scripts\python.exe .\NES_TangNano4K\tools\sim_litex_hyperram.py --depth 2 --latency 7 --gap 0
```

## 范围

这些结果为理想数字模型下的源级 RTL 仿真。没有验证厂商器件的电气时序、板级布线、刷新、可变延迟、突发、真实跨时钟亚稳态或 NES 集成。ACK 周期为所测条件下的观测值，尚未证明所有条件下的最坏延迟。写 ACK 不代表器件已完成物理写入。
