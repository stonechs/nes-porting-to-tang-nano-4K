"""Optional SpriteSet equivalence check against the V3.1.26 release tag."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
RTL = "NES_TangNano4K/NES/fpganes/src/ppu.v"


def instrument(source, prefix):
    """Expose the eight full slot states without changing the design files."""
    start = re.search(r"\bmodule\s+Sprite\b", source).start()
    end = source.index("endmodule", source.index("module SpriteSet(", start))
    body = source[start:end]
    port = "output is_sprite0)"
    if body.count(port) != 1:
        raise ValueError("Unexpected SpriteSet interface")
    body = body.replace(port, "output is_sprite0, output [215:0] snapshot)")
    slots = ", ".join("load_out" + str(k) for k in range(8))
    body += "  assign snapshot = {" + slots + "};\nendmodule\n"
    return re.sub(r"\bSprite(Set)?\b", lambda m: prefix + m[0], body)


# One symbolic input word per dot. No constraints on attributes, X or CHR.
MITER = """
module compare(input clk, input ce, input [26:0] data, input [8:0] dot,
               input fetch, input outside_fetch, output same_state, output same_output, output held);
  reg [8:0] counter = 9'd256;
  always @(posedge clk) counter <= counter + 1'b1;
  wire [8:0] cycle = fetch ? counter : (outside_fetch && dot[8:6] == 3'b100 ? 9'd320 : dot);
  wire [2:0] phase = cycle[2:0];
  wire [3:0] load = cycle[8:6] == 3'b100 ?
      {phase == 5, phase == 7, phase == 3, phase == 2} : 4'd0;
  wire [4:0] a, b;
  wire a0, b0;
  wire [215:0] sa, sb;
  old_SpriteSet orig(clk, ce, !cycle[8], load, data, a, a0, sa);
  SpriteSet test(clk, ce, cycle, load, data, b, b0, sb);
  assign same_output = {a0,a} == {b0,b};
  assign same_state = sa == sb;
  reg [431:0] previous;
  always @(posedge clk) previous <= {sa,sb};
  assign held = {sa,sb} == previous;
endmodule
"""

CHECKS = {
    # Independent initial states must converge after one complete fetch.
    "full reload": "-seq 65 -set fetch 1 -set ce 1 -prove-skip 64 -prove same_state 1",
    "fetch outputs": "-seq 65 -set fetch 1 -set ce 1 -set-at 1 same_state 1 -prove same_output 1",
    "draw or blank": ("-seq 2 -set fetch 0 -set outside_fetch 1 -set-at 1 same_state 1 "
                      "-prove same_state 1 -prove same_output 1"),
    "CE pause": "-seq 2 -set fetch 0 -set ce 0 -prove-skip 1 -prove held 1",
}


def main():
    baseline = subprocess.check_output(
        ["git", "show", "V3.1.26:" + RTL], cwd=ROOT
    ).decode("utf-8")
    source = instrument(baseline, "old_") + instrument((ROOT / RTL).read_text(encoding="utf-8"), "")
    env = os.environ.copy()
    if os.name == "nt" and "LOCALAPPDATA" in env:
        suite = Path(env["LOCALAPPDATA"]) / "oss-cad-suite"
        env["PATH"] = os.pathsep.join([str(suite / "bin"), str(suite / "lib"), env["PATH"]])
    yosys = shutil.which("yosys", path=env["PATH"])
    if not yosys:
        raise RuntimeError("Yosys not found")
    root = ROOT / "NES_TangNano4K"
    version = (root / "VERSION").read_text(encoding="utf-8-sig").strip()
    if not re.fullmatch(r"V[0-9]+(\.[0-9]+){1,2}", version):
        raise ValueError("Invalid NES version")
    work = root / "build" / version / "sim"
    work.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        path = Path(tmp)
        (path / "miter.sv").write_text(source + MITER, encoding="utf-8")
        for name, opts in CHECKS.items():
            prep = "read_verilog -sv miter.sv; prep -top compare -flatten; memory_map; opt; "
            subprocess.run([yosys, "-q", "-p", prep + "sat -verify " + opts],
                           cwd=path, env=env, check=True)
            print("PASS:", name, flush=True)


if __name__ == "__main__":
    main()
