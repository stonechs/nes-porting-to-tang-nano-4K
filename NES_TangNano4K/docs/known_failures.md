# Tang Nano 4K 已知构建问题

## 2026-12-23 · V3.1.23 · 二级 OAM 的 RAM 属性未实现预期映射

基线 `dc7e5b7`，Gowin V1.9.11.03 Education，GW1NSR-4C。用 76 项 case 加输出寄存器描述 TND 表，给 32×8 的 sprtemp 增加 `ram_style = "block"` 和下降沿读寄存器。执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1` 后虽然构建成功，`NES4K_syn_rsc.xml` 中 lookup 仍占 1 BSRAM，sprite_ram 仍为 1 BSRAM 和 289 FF（基线 281）。空闲 CLS 降到 21。保留工作树 `build/A/` 对照，改用五组组合常量和显式 SDPB 后才确认二级 OAM 进入独立物理块。详见[资源对照](ppu_oam_area_v3.1.23.md)。

## 2026-12-23 · V3.1.20 · APU 混音表无法使用真双口 DP

在 `722e1be` 基础上把 `ApuLookupTable` 改成一块 16 位 DP，两口同步读 Pulse 和 TND。Gowin 仿真库通过全部 6293 组混音测试，但在 GW1NSR-LV4CQN48PC6/I5 上执行 `powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1` 时，Gowin EDA V1.9.11.03 Education 报 `ERROR (RP0011) ... there is no DP resource in current device`。当前继续采用单口 SP 加逻辑查表。若目标器件和可用原语没有变化，不再尝试相同的 DP 映射。

[测试方式与其他面积对照](apu_area_v3.1.20.md)。本地失败源码与日志保存在本轮工作树 `build/A/`。
