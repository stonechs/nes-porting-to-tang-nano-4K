# Tang Nano 4K NES V2.0.8 工具更新

V2.0.8 更新 PC 端 USER1 加载器，支持直接输入标准 iNES `.nes`。FPGA 位流沿用 V2.0.7，内容和 SHA256 保持不变。

## 使用

先用 Gowin Programmer 的 SRAM Program and Verify 加载 `NES4K_V2.0.7.fs`。关闭虚拟手柄窗口后，在本目录执行

```powershell
py -3 .\load_rom_user1.py D:\path\to\mario.nes --channel 0
py -3 .\virtual_controller.py --channel 0
```

加载器自动解析文件头，生成 64 KiB PRG 区、8 KiB CHR 区和配置及有效标记，经 USER1 写入并全量回读。也可继续传入已准备好的 `.bin` 载荷。默认使用 Gowin Programmer 的 `ftd2xx.dll`，可用 `--ftd2xx <路径>` 指定。

支持 iNES Mapper 0，PRG 为 16 或 32 KiB，CHR 为 8 KiB ROM 或 8 KiB RAM。暂不支持 NES 2.0、Trainer、四屏镜像和其他 Mapper。脚本会在连接硬件前检查文件格式和长度。电池存档不提供持久化。

## 验证

2026-12-16，Python 单元测试通过，本地 Mario 转换结果与此前载荷逐字节一致。本次未操作实板。V2.0.7 的板级验证与时序限制见其发布记录。
