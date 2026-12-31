# 游戏介绍与致谢

感谢 [Shiru](https://shiru.untergrund.net/software.shtml) 和 [Alchemishty](https://github.com/Alchemishty/NES-Snake) 将作品放入公有领域，让大家可以用完整游戏体验 NES 模拟器，也可以从源码了解 6502 和 PPU 如何配合工作。四款游戏均使用 Mapper 0（NROM）。[授权原文、发行来源和 ROM 校验值](LICENSES.md)

## Lan Master · 连接电脑

旋转电缆和电脑，让关卡中所有电脑连成一个网络。关卡密码可以用来继续游戏。

Shiru 负责程序、美术和音乐。感谢手册列出的测试者 Gibson、0xabad1dea、Brad、Alone Coder 和 mbrenaman。

[游戏手册](licenses/lan_master/manual.pdf) · [开发笔记](licenses/lan_master/notes.txt)

## Lawn Mower · 割草机

割草机一直向前移动。你要规划路线、补充燃料，在油耗尽前剪完草坪。游戏共有十块草坪。

Shiru 负责程序、美术和音乐。感谢手册列出的测试者 Alone Coder、B00daW、Pinball Wizzard 和 MrFTBN。

[游戏手册](licenses/lawn_mower/manual.pdf) · [开发笔记](licenses/lawn_mower/notes.txt)

## Chase · 追逐

在迷宫中绕开敌人，收集关卡里的物品。Shiru 为介绍如何使用 cc65 和 C 语言开发 NES 游戏而编写了这个示例。

[作者说明](licenses/chase/readme.txt) · [源码署名](licenses/chase/game.c-header.txt)

## NES Snake · 贪吃蛇

用方向键控制蛇吃掉食物，避开墙壁和自己的身体。游戏结束后按 Start 重新开始。

Alchemishty 用 6502 汇编编写了这款游戏，并在项目文档中解释了如何用背景图块绘制蛇身、食物和墙壁。

[操作与实现说明](licenses/snake/README.md)
