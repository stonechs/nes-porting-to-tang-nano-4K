# 把红白机塞进 4K FPGA

2026-12-30 · Tang Nano 4K NES V3.1.40 · 中文技术介绍片

本片根据[移植复盘](../../NES_TangNano4K_development_retrospective.md)改编。从《三只小猪》标题页的蓝块开始，讲述显示时序、帧同步、外存读取和片上存储器复用。三段实机画面和游戏原声取自本项目保存的 [Pig](../pig.mp4)、[Mario](../mario.mp4) 和 [Balloon](../balloon.mp4)。历史故障画面来自[调试截图](../../images/retrospective/)。旁白由本地中文语音模型合成。

## 投稿素材

- [封面](NES4K_cover.png)为 1920 × 1080 PNG。
- [投稿文案](投稿文案.txt)包含标题、简介、章节时间、工程链接及建议标签。
- [旁白稿](旁白稿.md)按场景列出解说词。
- [中文字幕](NES4K.zh-CN.srt)包含 66 条带时间码的字幕。视频已有内嵌画面字幕，播放时可关闭额外字幕轨。

本地成片 `NES4K_Bilibili_1080p.mp4` 和五件套 `NES4K_Bilibili.zip` 存放在本目录，未纳入 Git。成片为 H.264、1920 × 1080、30 fps，共 8,540 帧。AAC 音轨为 48 kHz，时长与视频一致，约 4 分 45 秒。

## 制作记录

- 在 Windows 上使用 Python 3.12、Pillow 13.0.0、NumPy 2.5.5、OpenCV 5.1.0、PyAV 19.1.0 和 FFmpeg 9.0.2。中文合成使用 sherpa-onnx 2.0.4 与 MeloTTS zh_en。
- 本机制作目录为 `NES_TangNano4K/build/V3.1.40/bilibili/`。其中 `edit_sources.zip` 备份解说分段、配音 WAV、时间线和渲染脚本。编辑工程依赖上面列出的原始录像、截图和本机字体。
- 检查了画面抽帧、字幕时序、音视频轨道时长和投稿包文件。实板数据和数字仿真分别标注，本次制作没有重新测试 FPGA。
