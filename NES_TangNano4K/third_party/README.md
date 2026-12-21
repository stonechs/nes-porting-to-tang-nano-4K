# LiteX HyperRAM

综合直接使用 `NES/fpganes/src/litex_hyperram_core.v`，无需安装 Python 或 LiteX。

重新生成 RTL 需要 Python 3.12、Migen 0.10.0 和本次使用的 LiteX 源码。生成时的 `litex/soc/cores/hyperbus.py` SHA256 为 `4EC15ED751993D827C7179393A4C8D09B2FFB0C24F140BDE2CBBA1C66B5C4193`。生成器按读写方向设置延迟。

```powershell
python .\tools\generate_litex_hyperram.py --litex-root <LiteX源码根目录>
```

LiteX 许可见 [BSD 2-Clause](licenses/LiteX-BSD-2-Clause.txt)。
