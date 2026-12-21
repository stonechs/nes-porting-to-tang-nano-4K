import argparse
from pathlib import Path
from types import SimpleNamespace
import sys

def generate(root, output, latency, burst, write_latency=None):
    sys.path.insert(0, str(root))
    from migen import Module, Signal, Mux
    from migen.fhdl import verilog
    from litex.soc.cores.hyperbus import HyperRAM
    widths=dict(clk=1,rst_n=1,cs_n=1,dq_o=8,dq_i=8,dq_oe=1,rwds_o=1,rwds_i=1,rwds_oe=1)
    pads=SimpleNamespace(**{n:Signal(w,name_override="hr_"+n) for n,w in widths.items()})
    top=Module()
    if write_latency is None:
        top.submodules.ram=ram=HyperRAM(pads, latency=latency, clk_ratio="2:1", with_bursting=burst)
    else:
        top.submodules.ram=ram=HyperRAM(pads, latency=latency, clk_ratio="2:1",
                                       with_bursting=burst, with_csr=False)
        # bus_we is latched by the controller before LATENCY-WAIT.
        top.comb += ram.core.latency.eq(Mux(ram.core.bus_we, write_latency, latency))
    reset_req=Signal(name_override="hr_reset_req")
    top.comb += ram.core.rst.eq(reset_req)
    ios=set(vars(pads).values())|{reset_req}
    ios.update(getattr(ram.bus,n) for n in ("adr","dat_w","dat_r","sel","cyc","stb","ack","we","cti","bte"))
    header=("// Generated from LiteX hyperbus.py.\n"
            "// Copyright (c) 2019-2024 Florent Kermarrec <florent@enjoy-digital.fr>\n"
            "// Copyright (c) 2024 MoTeC <www.motec.com.au>\n"
            "// SPDX-License-Identifier: BSD-2-Clause\n")
    output.write_text(header+str(verilog.convert(top,ios=ios,name="litex_hyperram_safe_core")),encoding="utf-8")

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--litex-root",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    p.add_argument("--latency",type=int,required=True)
    p.add_argument("--burst",type=int,choices=(0,1),required=True)
    p.add_argument("--write-latency",type=int)
    a=p.parse_args()
    generate(a.litex_root,a.output,a.latency,bool(a.burst),a.write_latency)
