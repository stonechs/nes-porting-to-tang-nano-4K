# V3.0.4 DMC 裁剪

4K 顶层默认定义 `NES_4K_NO_DMC`。该开关通过 NES 和 APU 的 `ENABLE_DMC` 参数，在展开时移除 DMC 采样器。其他工程的参数默认保留 DMC。

- 保留 Pulse 1、Pulse 2、Triangle、Noise 和 HDMI-a 输出。
- DMC 的 DAC 输出、DMA 请求、地址、IRQ 和活动状态固定为零。
- `$4010–$4013` 的 DMC 写入失效，`$4015` 的 DMC 位不启动采样。游戏依赖 DMC 的音效会缺失。
- OAM DMA 和 APU 帧中断保留。

专项仿真对比启用 DMC 的参考 APU 与裁剪版，检查四路活动、混音一致、DMC 无请求和中断。运行 `NES/fpganes_4k/tests/run_apu_dmc_trim_tb.ps1` 时以 `NES_TangNano4K` 为工作目录。

HDMI 音频仍为 48 kHz / 16 bit。构建资源、时序和位流信息见 [V3.0.4 交付说明](../dist/V3.0.4/README.md)。
