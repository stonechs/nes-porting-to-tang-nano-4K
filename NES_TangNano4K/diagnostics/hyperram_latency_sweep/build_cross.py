"""Build mixed read/write latency diagnostics without programming hardware."""
from pathlib import Path
import argparse,hashlib,json,secrets,time
import run_sweep as s

parser=argparse.ArgumentParser()
parser.add_argument("--no-burst",action="store_true")
args=parser.parse_args()
burst=0 if args.no_burst else 1

session=s.HERE/"build"/(time.strftime("%Y%m%d-%H%M%S")+"-cross-"+secrets.token_hex(3))
session.mkdir(parents=True)
rows=[]
seeds=set()
for read,write in [(7,7),(7,3),(3,7)]:
    seed=secrets.randbits(32)
    while seed in seeds:
        seed=secrets.randbits(32)
    seeds.add(seed)
    case=session/f"read{read}_write{write}"
    case.mkdir()
    (case/"hyperram_bist_top.v").write_text(
        (s.HERE/"hyperram_bist_top.v.in").read_text().replace("SEEDHEX",f"{seed:08X}"))
    s.project(case)
    s.call([s.DEFAULT_PY,s.HERE/"generate.py","--litex-root",s.DEFAULT_LITEX,
            "--output",case/"litex_hyperram_safe_core.v","--latency",read,
            "--write-latency",write,"--burst",burst],log=case/"generate.log")
    tb=(s.HERE/"hyperram_cross_tb.sv.in").read_text().replace(
        "READ_LATENCY=7, WRITE_LATENCY=7",f"READ_LATENCY={read}, WRITE_LATENCY={write}")
    (case/"hyperram_bist_tb.sv").write_text(tb)
    print(f"Build read={read} write={write} seed={seed:08X}",flush=True)
    s.call([s.GOWIN/"IDE/bin/gw_sh.exe","run.tcl"],cwd=case,log=case/"build.log")
    s.call(["powershell","-NoProfile","-ExecutionPolicy","Bypass","-File",s.HERE/"test.ps1","-Case",case],
           log=case/"sim.log")
    fs=case/"impl/pnr/hyperram_bist.fs"
    rows.append(dict(read_latency=read,write_latency=write,burst=burst,seed=f"{seed:08X}",
                     sha256=hashlib.sha256(fs.read_bytes()).hexdigest(),case=str(case)))
manifest=session/"results.json"
manifest.write_text(json.dumps(rows,indent=2))
print(f"Results: {manifest}",flush=True)
