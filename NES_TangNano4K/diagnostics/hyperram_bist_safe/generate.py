import argparse
from pathlib import Path
from types import SimpleNamespace
import sys
parser=argparse.ArgumentParser()
parser.add_argument("--litex-root",required=True)
args=parser.parse_args()
sys.path.insert(0,args.litex_root)
from migen import Module, Signal
from migen.fhdl import verilog
from litex.soc.cores.hyperbus import HyperRAM
widths=dict(clk=1,rst_n=1,cs_n=1,dq_o=8,dq_i=8,dq_oe=1,rwds_o=1,rwds_i=1,rwds_oe=1)
pads=SimpleNamespace(**{n:Signal(w,name_override="hr_"+n) for n,w in widths.items()})
top=Module()
# Keep upstream defaults except the system/PHY ratio.
top.submodules.ram=ram=HyperRAM(pads,clk_ratio="2:1")
reset_req=Signal(name_override="hr_reset_req")
top.comb += ram.core.rst.eq(reset_req)
ios=set(vars(pads).values())|{reset_req}
ios.update(getattr(ram.bus,n) for n in ("adr","dat_w","dat_r","sel","cyc","stb","ack","we","cti","bte"))
Path(__file__).with_name("litex_hyperram_safe_core.v").write_text(
    "// Generated from LiteX hyperbus.py; defaults except clk_ratio=2:1.\n"
    "// Copyright (c) 2019-2024 Florent Kermarrec <florent@enjoy-digital.fr>\n"
    "// Copyright (c) 2024 MoTeC <www.motec.com.au>\n"
    "// SPDX-License-Identifier: BSD-2-Clause\n"+
    str(verilog.convert(top,ios=ios,name="litex_hyperram_safe_core")),encoding="utf-8")
