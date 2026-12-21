"""Build fresh seeded HyperRAM BIST cases; optionally program volatile SRAM and read USER2."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import time
from xml.sax.saxutils import escape

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
DEFAULT_LITEX=Path(r"D:\2026work\hi631nes\3party\litex")
DEFAULT_PY=Path(r"D:\2026work\hi631nes\3party\evaluation\build\venv\Scripts\python.exe")
GOWIN=Path(r"C:\Gowin\Gowin_V1.9.11.03_Education_x64")
CASES=[(7,1),(3,1),(5,1),(4,1),(6,1),(3,0),(7,0)]

def call(args, cwd=None, log=None):
    r=subprocess.run([str(x) for x in args],cwd=cwd,stdout=subprocess.PIPE,
                     stderr=subprocess.STDOUT,text=True,errors="replace",
                     env={**os.environ,"PYTHONDONTWRITEBYTECODE":"1"})
    if log: log.write_text(r.stdout,encoding="utf-8")
    if r.returncode: raise RuntimeError(f"Exit {r.returncode}: {args}; log={log}\n{r.stdout[-1000:]}")
    return r.stdout

def project(case):
    files=[case/"hyperram_bist_top.v", HERE/"hyperram_bist_engine.v",
           HERE/"hyperram_safe_bridge.v",case/"litex_hyperram_safe_core.v",
           HERE/"hyperram_pll75.v",ROOT/"NES/fpganes/src/jtag_loader/gw_jtag.v",
           case/"bist.cst",case/"bist.sdc"]
    entries=[]
    for f in files:
        typ={".v":"verilog",".cst":"cst",".sdc":"sdc"}[f.suffix]
        entries.append(f'  <File path="{escape(os.path.relpath(f,case).replace(chr(92),"/"))}" type="file.{typ}" enable="1"/>')
    (case/"hyperram_bist.gprj").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE gowin-fpga-project>\n'
        '<Project><Template>FPGA</Template><Version>5</Version>'
        '<Device name="GW1NSR-4C" pn="GW1NSR-LV4CQN48PC6/I5">gw1nsr4c-000</Device>\n'
        '<FileList>\n'+'\n'.join(entries)+'\n</FileList></Project>\n',encoding="utf-8")
    for n in ("bist.cst","bist.sdc","run.tcl"):
        shutil.copyfile(HERE/n,case/n)

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--program",action="store_true",help="Program volatile SRAM for each case, then read status")
    p.add_argument("--resume",type=Path,help="Program a previously built, unprogrammed results.json")
    p.add_argument("--litex-root",type=Path,default=DEFAULT_LITEX)
    p.add_argument("--python",type=Path,default=DEFAULT_PY)
    a=p.parse_args()
    if a.resume:
        if not a.program: p.error("--resume requires --program")
        manifest=a.resume.resolve()
        results=json.loads(manifest.read_text(encoding="utf-8"))
        if any("program_attempted" in row or "read_exit" in row for row in results):
            raise RuntimeError("Session already programmed; build a new session for fresh data")
        for row in results:
            fs=Path(row["case"])/"impl/pnr/hyperram_bist.fs"
            if hashlib.sha256(fs.read_bytes()).hexdigest()!=row["sha256"]:
                raise RuntimeError(f"Bitstream changed: {fs}")
    else:
        session=HERE/"build"/(time.strftime("%Y%m%d-%H%M%S")+"-"+secrets.token_hex(3))
        session.mkdir(parents=True)
        results=[]
        seeds=set()
        for latency,burst in CASES:
            seed=secrets.randbits(32)
            def valid_seed(value):
                lanes=[((value>>(8*i))&255) ^ (0x12+0x22*i) for i in range(4)]
                prior=(~(0x008d00a9 ^ value)) & 0xffffffff
                return (len(set(lanes))==4 and
                        all(lanes[i]!=((prior>>(8*i))&255) for i in range(4)))
            while seed in seeds or not valid_seed(seed): seed=secrets.randbits(32)
            seeds.add(seed)
            case=session/f"lat{latency}_burst{burst}"
            case.mkdir()
            (case/"hyperram_bist_top.v").write_text(
                (HERE/"hyperram_bist_top.v.in").read_text(encoding="utf-8").replace("SEEDHEX",f"{seed:08X}"),
                encoding="utf-8")
            project(case)
            call([a.python,HERE/"generate.py","--litex-root",a.litex_root,
                  "--output",case/"litex_hyperram_safe_core.v","--latency",latency,"--burst",burst],
                 log=case/"generate.log")
            (case/"hyperram_bist_tb.sv").write_text(
                (HERE/"hyperram_bist_tb.sv").read_text(encoding="utf-8").replace(
                    "localparam LATENCY=7;",f"localparam LATENCY={latency};"),
                encoding="utf-8")
            print(f"Build latency={latency} burst={burst} seed={seed:08X}",flush=True)
            call([GOWIN/"IDE/bin/gw_sh.exe","run.tcl"],cwd=case,log=case/"build.log")
            call(["powershell","-NoProfile","-ExecutionPolicy","Bypass","-File",HERE/"test.ps1","-Case",case],
                 log=case/"sim.log")
            fs=case/"impl/pnr/hyperram_bist.fs"
            if not fs.is_file(): raise RuntimeError(f"No bitstream: {case}")
            results.append(dict(latency=latency,burst=burst,seed=f"{seed:08X}",
                                sha256=hashlib.sha256(fs.read_bytes()).hexdigest(),case=str(case)))
        manifest=session/"results.json"
        manifest.write_text(json.dumps(results,indent=2),encoding="utf-8")
    if a.program:
        for row in results:
            case=Path(row["case"])
            print(f"Program/read {row}",flush=True)
            call([GOWIN/"Programmer/bin/programmer_cli.exe","--device","GW1NSR-4C",
                  "--operation_index","4","--cable","Gowin USB Cable(FT2CH)","--channel","0",
                  "--fsFile",case/"impl/pnr/hyperram_bist.fs"],log=case/"program.log")
            # Exit 1 means an actual BIST failure; exit 2 means no reliable status.
            r=subprocess.run([sys.executable,str(HERE/"read_bist.py")],capture_output=True,
                             text=True,errors="replace")
            (case/"read.log").write_text(r.stdout+r.stderr,encoding="utf-8")
            row["read_exit"]=r.returncode
            row["read_output"]=r.stdout
            manifest.write_text(json.dumps(results,indent=2),encoding="utf-8")
            print(r.stdout.strip(),flush=True)
            if r.returncode not in (0,1):
                raise RuntimeError("Inconclusive JTAG status; sweep stopped")
    print(f"Results: {manifest}",flush=True)

if __name__=="__main__":
    main()
