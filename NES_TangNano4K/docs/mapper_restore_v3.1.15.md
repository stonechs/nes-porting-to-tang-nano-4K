# V3.1.15 Mapper 恢复诊断

恢复 V3.1.12 的 MultiMapper 实例和地址译码。4K 顶层仍将 Mapper 编号固定为 0，使用原有 Mapper28 NROM 模式。APU 保持关闭，Gowin HyperRAM 桥保持 V3.1.13 实现。

Gowin 综合、布局布线及位流生成成功。逻辑 3715/4608，BSRAM 9/10。时钟关系警告仍存在，未完成时序签核。

SRAM Program and Verify 成功，Balloon USER1 回读 18434 个 32 位字一致。未写 Flash。画面待实板观察。

位流位于 `build/gowin_mapper_restore_3115_20261223/NES/fpganes_4k/impl/pnr/fpganes_4k.fs`，SHA256 为 `1378D14D6A9F83B24F135A3C2AA8B67A7A7A81C5AD7D408346CDE3F761DC1F50`。
