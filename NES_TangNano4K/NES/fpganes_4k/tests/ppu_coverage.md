# PPU 单元回归范围

日期：2026-12-12  
目标 RTL：`NES/fpganes/src/ppu.v` 当前工作树版本。  
运行入口：`powershell -ExecutionPolicy Bypass -File tests/run_ppu_regression.ps1`

## 覆盖项

| RTL 模块/路径 | 当前自动断言 |
| --- | --- |
| `LoopyGen` | `$2005` fine-X、`$2002` 清写入翻转位、`$2006` 高低字节装载、`$2007` 读写地址递增 1/32、渲染期 coarse-X 回卷/水平 nametable 翻转、fine-Y 与 coarse-Y 回卷、cycle 256 水平拷贝、pre-render cycle 304 全地址拷贝 |
| `ClockGen` | reset、CE 暂停、341-dot 普通行、VBlank 进入/退出、pre-render 行、渲染奇数帧 pre-render dot skip |
| `Sprite` / `SpriteSet` | OAM 顺序优先级、透明 sprite-zero 后继补位、X 计数与移位由流水/顶层用例检查、sprite-zero 来源标志 |
| `SpriteRAM` | OAM 写入、二级 OAM 行选择、8 个精灵的取数/绘制、第 9 个精灵 overflow；顶层另查 OAM 属性位屏蔽、OAMADDR 递增/回卷和读回 |
| `SpriteAddressGen` | 8x8/8x16 pattern 地址选择、X/Y 翻转、dummy sprite 透明化及 pattern 数据装载 |
| `BgPainter` | name-table 字节锁存、attribute 四象限选择、pattern-plane 装载和移位后像素输出 |
| `PaletteRam` | 读写、通用背景色镜像地址、镜像地址写保护 |
| `PixelMuxer` | 前景精灵覆盖、后景精灵受不透明背景遮挡、背景透明时精灵显示、精灵透明时背景显示 |
| `PPU` 顶层 | `$2001` 渲染使能、`$2004` OAM 路径、`$2007` 非调色板写/读延迟、调色板写路由、VBlank/NMI 状态及 `$2002` 清除 |
| PPU 精灵集成 | 真实时钟到指定扫描线、OAM 评估、sprite pattern 取数、X=10..17 输出、opaque BG 条件下 sprite-zero hit、精灵窗口探针和逐帧像素计数 |

## 尚未覆盖的范围

这是当前 RTL 的模块级回归，不是完整 NES PPU 硬件兼容性认证。尚未穷尽的项目包括：所有 `$2000-$2007` 读写边沿组合、渲染期间各寄存器写入的真实硬件冲突行为、所有 fine-X/滚动组合与跨 nametable 场景、sprite overflow 的硬件 bug 变体、sprite-zero hit 的所有左右边界/透明像素组合、所有 8x16 翻转/边界排列，以及多种 mapper 对 PPU A12/取数周期的依赖。相关行为仍需增补专用用例或以 NES 测试 ROM 做兼容性验证。

这些用例验证 RTL 仿真行为，不覆盖 Gowin 综合/布局布线、板上 PPU 显示链路或 HyperRAM/CHR 物理实现。
