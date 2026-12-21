"""Generate the x8, 32-bit, non-burst LiteX HyperRAM core for the 4K experiment."""
from pathlib import Path
import argparse
import sys
from types import SimpleNamespace

parser = argparse.ArgumentParser()
parser.add_argument("--litex-root", type=Path, required=True)
args = parser.parse_args()
sys.path.insert(0, str(args.litex_root.resolve()))
from migen import Module, Signal, Mux
from migen.fhdl import verilog
from litex.soc.cores.hyperbus import HyperRAM

widths = dict(clk=1, rst_n=1, cs_n=1, dq_o=8, dq_i=8, dq_oe=1,
              rwds_o=1, rwds_i=1, rwds_oe=1)
pads = SimpleNamespace(**{n: Signal(w, name_override="hr_" + n) for n, w in widths.items()})
top = Module()
top.submodules.ram = ram = HyperRAM(pads, clk_ratio="2:1", latency=3,
    latency_mode="fixed", with_bursting=False, with_csr=False, bus_standard="wishbone")
# The controller latches bus_we before entering its latency wait state.
# The device configuration is unchanged. Writes retain the tested delay of 7.
top.comb += ram.core.latency.eq(Mux(ram.core.bus_we, 7, 3))
reset_req = Signal(name_override="hr_reset_req")
top.comb += ram.core.rst.eq(reset_req)
ios = set(vars(pads).values()) | {reset_req}
ios.update(getattr(ram.bus, n) for n in ("adr", "dat_w", "dat_r", "sel", "cyc", "stb", "ack", "we", "cti", "bte"))
out = Path(__file__).resolve().parents[1] / "NES/fpganes/src/litex_hyperram_core.v"
header = '// Generated from LiteX hyperbus.py by tools/generate_litex_hyperram.py.\n// Copyright (c) 2019-2024 Florent Kermarrec <florent@enjoy-digital.fr>\n// Copyright (c) 2024 MoTeC <www.motec.com.au>\n// SPDX-License-Identifier: BSD-2-Clause\n// License: third_party/licenses/LiteX-BSD-2-Clause.txt\n'
out.write_text(header + str(verilog.convert(top, ios=ios, name="litex_hyperram_core")), encoding="utf-8")
print(out)
