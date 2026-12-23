# Gowin HyperRAM CPU 事务测试

针对 2026-12-23 黑屏排查使用的 Gowin IP 适配实验版。rtl_snapshot 保存当时的适配层、内存控制器和关闭 APU 的 NES RTL。其余 CPU、PPU 等源码来自项目当前目录。

## 运行

在仓库根目录执行

    powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\diagnostics\gowin_hyperram_cpu\run.ps1

可传入 -MarioRom <本地 iNES 文件路径>，额外检查 Mario 启动阶段。支持无 trainer 的 32 KiB PRG 文件。ROM 不随测试分发。

需要本机 OSS CAD Suite 的 Verilator 和 Visual Studio C++ Build Tools。生成文件保存在 build/gowin_hyperram_cpu_tests 下。

## 覆盖

- 256 个字节地址，覆盖 16 字节突发内全部偏移、32 位数据和有效掩码。
- 检查请求保持时 ACK 和数据稳定，撤销请求后 ACK 释放。
- 使用实际 NES CPU、缓存及内存控制器验证复位向量、指令执行和本地 RAM 写读结果。
- 模型读等待为 0、5、20、60 个用户时钟周期，随后返回四个 32 位数据拍。
- 可选真实 Mario PRG 检查 CPU 跳入 0x8000 并写入 PPU 寄存器。此项只覆盖启动阶段。

## 限制

高云 IP 使用事务级读模型替代。模型假定 IP 按顺序返回四拍数据，不模拟 HyperRAM 引脚、校准、RWDS、物理时序或刷新。测试未覆盖写事务、完整游戏运行和 HDMI 输出。实板黑屏原因仍需结合真实 IP 的接口波形确认。
