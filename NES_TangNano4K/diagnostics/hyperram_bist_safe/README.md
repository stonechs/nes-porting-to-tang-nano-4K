
# 独立 LiteX HyperRAM 安全配置实测

2026-12-21，acpu 实验分支。无 NES、无 LED，测试状态通过 USER2 读取。JTAG 不参与 HyperRAM 写入。

## 配置

- PHY 时钟 75 MHz，用户接口 37.5 MHz，LiteX 比例 2:1。
- LiteX 默认固定延迟 7、突发开启、CSR 开启、FIFO 深度 4、`cs_high_cycles=9`。CSR 未接到外部总线。
- Wishbone 以单笔访问使用，整字及字节写入均由独立状态机发起。
- 与此前失败的 2:1 配置相比，同时改变了延迟和突发等参数，无法单独归因。
- 读取通路使用 Gowin `syn_noprune` 保留独立 JTAG 实例。首次未保留的版本 USER2 读零，结果不明。

## 验证

- Verilator 数字模型通过，68 字节写入，包含 16 个分散整字和 4 个字节写入。
- Gowin 综合、布局布线、位流生成完成。SRAM Program and Verify 成功，未写 Flash。
- 修订版 USER2 连续三次读取 `0xFF`，解码 BIST 为 `0xA5`，整字和字节读回比对通过。
- 位流 SHA256 为 `66E5D78ABB89E0C03AD061C451FF505508F5317E6E22A6FA716C3F7F3F1638AD`。

## 复现

从仓库根目录读取当前板上状态

```powershell
py -3 .\NES_TangNano4K\diagnostics\hyperram_bist_safe\read_bist.py
```

返回码 0 为通过，1 为比对失败或超时，2 为状态不明。测试范围是 64 KiB 区域内的抽样地址，尚未验证全容量、连续高速访问或 NES 集成。

## 重建说明

为减少对实验分支其他修改的依赖，测试状态机和 PLL 已复制到本目录，内容与实测构建一致。路径调整后重新综合布线成功。重建位流 SHA256 为 `DE55BE39E4F14AD9446D9FD12DEF4B05E50908F6441EDF526AC3173D5401CB6B`，尚未单独上板。实际下载的位流保存在本目录被忽略的 `impl/programmed_safe.fs`。
