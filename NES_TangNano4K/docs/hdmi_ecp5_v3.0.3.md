# V3.0.3 HDMI-a 接入

4K 顶层使用 HDMIAudio 的 ECP5 派生 HDMI 核心，取代原 DVI-only 输出。目标为 640×480、25.2 MHz 像素时钟、126 MHz 串行时钟，音频为 48 kHz、16 bit，左右声道同一份 NES APU PCM。NES、HyperRAM 和游戏输入时钟保持原配置。

## 实现

- `src/hdmi_ecp5` 位于 `NES/fpganes/src`，包含 ECP5 派生编码、数据岛、音频和视频 InfoFrame、BCH 与高云 OSER10 适配，许可证随源码保留。
- 参考 HDMIAudio 的 `experiments/ecp5-ode-board`，ECP5 核心提交为 `221d6ad4d462573fdce64ff48bf86a85ac8b5a05`。其 hdl-util/hdmi 上游快照提交为 `517e21413d90affef34584c535e366be85a6b4cb`。
- `NES4KHdmiAudio` 通过请求和应答翻转同步传递 NES PCM。像素域每 525 拍采样一次。ACR 使用固定 N=6144、CTS=25200，与 25.2 MHz / 48 kHz 匹配。若修改像素或音频频率，需同步修改 ACR 和采样节拍。
- 为适应 4K 资源，将 APU TND 查表放入单口 BSRAM，脉冲表保留逻辑查表。仿真用原查表作参考，专门测试使用高云原语模型检查两者一致。HDMI 音频封包直接选择已完成的双缓冲区，避免额外复制一组寄存器。
- 旧 DVI 模块保留供原有光栅回归使用。4K 顶层的 HDMI 输出不再实例化该模块。

## 验证

在项目根目录运行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1` 和 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1`。APU 原语测试需要 Gowin 的 gw1n 仿真库，脚本默认使用本机 Gowin V1.9.11.03 Education 路径。

HDMI 专项检查光栅、采样节拍、PCM 邮箱和音频、ACR、AVI 包类型。APU 测试遍历 6293 组有效输入。实际 HDMI 接收端音频、显示和板级时序仍需上板验证。资源与 STA 数据见对应版本的交付说明。
