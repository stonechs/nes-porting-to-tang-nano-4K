# 四款 NES 游戏的授权与来源

2026-12-30 核对。下列四款游戏均由原作者声明为公有领域（Public Domain）。声明仅对应各自的游戏，不涵盖本目录中的其他 ROM，也不改变模拟器的许可证。游戏介绍见[作者致谢](CREDITS.md)。

## ROM 校验记录

以下 SHA-256 针对含 16 字节 iNES 文件头的完整文件。已将四个本地文件与下列原始发行包或指定提交中的 ROM 逐字节比对，内容一致。文件名已统一为小写。

| 文件 | 字节数 | SHA-256 |
| --- | ---: | --- |
| [lan_master.nes](lan_master.nes) | 40,976 | `becfeafb80479c330333c9e9385417f68f3c88e85443dfb37b05ae9283f3ea45` |
| [lawn_mower.nes](lawn_mower.nes) | 24,592 | `181ef3ff1769a85ae98736e02809e65e5d758b453ebb43ec4b9fe60c93ad224c` |
| [chase.nes](chase.nes) | 24,592 | `e32a445436b916835547c9716d8f461bcbbf3f3edd87f68116bbc7eb2108e3c0` |
| [snake.nes](snake.nes) | 40,976 | `c13e3b1a39e09b4919312008a78a83343f08a69431c8ac495a1a0a07913761d1` |

如需复核，在本目录执行以下 PowerShell 命令。

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\lan_master.nes, .\lawn_mower.nes, .\chase.nes, .\snake.nes
```

## Shiru 的三款游戏

[作者发布页](https://shiru.untergrund.net/software.shtml)的 NES/Famicom 栏提供游戏和源码。核对时原站下载地址返回 HTTP 403，因此以下链接同时列出发行包的存档。手册和开发笔记均取自与本地 ROM 匹配的发行包。

### Lan Master

[原版手册第 2 页](licenses/lan_master/manual.pdf#page=2)写明 “It is free of charge, released into Public Domain”。第 4 页列出制作与测试人员。另见[原始开发笔记](licenses/lan_master/notes.txt)和[作者对游戏及源码的声明](https://www.youtube.com/watch?v=dRH2gcSHTrA)。

本地文件来自 [dbhq-uk/6502 的固定版本](https://github.com/dbhq-uk/6502/blob/59a2d86a7ccc47826793d1158200e83492d42064/roms/nes/Lan_Master.nes)，已比对[作者发行包存档](https://web.archive.org/web/20250815233727id_/https://shiru.untergrund.net/files/nes/lan_master.zip)中的 `lan_master/Lan_Master.nes`。

### Lawn Mower

[原版手册第 2 页](licenses/lawn_mower/manual.pdf#page=2)写明 “It is free of charge, released into Public Domain”。第 4 页列出制作与测试人员。另见[原始开发笔记](licenses/lawn_mower/notes.txt)和[作者对游戏及源码的声明](https://www.youtube.com/watch?v=LVw-TELhNvk)。

[作者发行包存档](https://web.archive.org/web/20250916162043id_/https://shiru.untergrund.net/files/nes/lawn_mower.zip)中的 `Lawn_Mower.nes` 与 [OpenEmu 收录版](https://github.com/OpenEmu/OpenEmu-Update/tree/master/Homebrew/NES/Lawn%20Mower)一致。

### Chase

Shiru 在[游戏发布说明](https://www.youtube.com/watch?v=dUTSpGH40kM)中明确写道 “The game is released into Public Domain.”

[作者发行包存档](https://web.archive.org/web/20250524165253id_/https://shiru.untergrund.net/files/nes/chase.zip)包含 `Chase.nes` 和[原始说明](licenses/chase/readme.txt)。包内没有单独的许可证或 PDF 手册。[源码署名与授权摘录](licenses/chase/game.c-header.txt)原样保留了 `src/game.c` 的前两行，其中的声明针对代码。

## Alchemishty 的 NES Snake

[原始 README 的 License 一节](licenses/snake/README.md#license)写明 “This project is released into the public domain.” 同一文件还包含操作说明、编译步骤和硬件规格。

[上游仓库](https://github.com/Alchemishty/NES-Snake/tree/32714b46759a922378bfa2c251d7e2b784c02397)中的 [snake.nes](https://github.com/Alchemishty/NES-Snake/blob/32714b46759a922378bfa2c251d7e2b784c02397/snake.nes) 与 [README.md](https://github.com/Alchemishty/NES-Snake/blob/32714b46759a922378bfa2c251d7e2b784c02397/README.md#license)取自同一提交。该版本没有独立许可证文件。
