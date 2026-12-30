"""Generate a joint logic implementation of L, A and B.

The optional don't-care set is an over-approximation of reachable CPU
(IR, State) pairs. All branch, carry and page-crossing decisions are allowed.
The source logic_decode equations, rather than the alternate ROM decoder,
are the reference for A and B.
"""
import argparse
import re
from pathlib import Path

MARK = "// BEGIN GENERATED JOINT MICROCODE LUT"
ap = argparse.ArgumentParser()
ap.add_argument("source", type=Path)
ap.add_argument("--dont-care", action="store_true")
ap.add_argument("--reachable", type=Path)
args = ap.parse_args()
text = args.source.read_text(encoding="utf-8")
base = text.split(MARK, 1)[0].rstrip() + "\n"
l = {int(i): int(v.replace("_", ""), 2)
     for i, v in re.findall(r"L\[(\d+)\]\s*=\s*9'b([01_]+)", base)}
assert len(l) == 2048 and l[0] == 0
def equations(name, var):
    out = {}
    for i, expr in re.findall(r"assign " + name + r"\[(\d+)\]\s*=\s*([^;]+);", base):
        expr = re.sub(r"\b" + var + r"\[(\d+)\]", r"((n >> \1) & 1)", expr)
        assert re.fullmatch(r"[n0-9xXa-fA-Fh'() &|~>\t\r\n]+", expr)
        out[int(i)] = compile(expr, "<table>", "eval")
    return out
ra, rb = equations("R", "M"), equations("b_lookup", "IR")
assert set(ra) == set(range(15)) and set(rb) == set(range(19))
def decode(eq, n):
    return sum((eval(e, {"__builtins__": {}}, {"n": n}) & 1) << i for i,e in eq.items())
r = [decode(ra, n) for n in range(32)]
b = [decode(rb, n) for n in range(256)]

# StateCtrl is L[8:7]. At state 0 the next opcode is arbitrary.
# AXCarry, JumpNoOverflow and JumpTaken are unconstrained.
seen = {(0, 0)}
pending = list(seen)
while pending:
    ir, state = pending.pop()
    ctrl = l[(ir << 3) | state] >> 7
    if ctrl == 0: successors = {(state + 1) & 7}
    elif ctrl == 1: successors = {4, 5}
    elif ctrl == 2:
        successors = {0, 2} if (ir & 31) == 16 and (state & 1) else {0}
    else: successors = {0, 4}
    for ni in (range(256) if state == 0 else (ir,)):
        for ns in successors:
            pair = (ni, ns)
            if pair not in seen:
                seen.add(pair)
                pending.append(pair)
if args.reachable:
    args.reachable.write_text("".join("1\n" if (n >> 3, n & 7) in seen else "0\n"
                                      for n in range(2048)), encoding="ascii")
expanded = []
cared = []
for n in range(2048):
    word = l[n]
    expanded.append(((word >> 5) << 15) | r[word & 31])
    cared.append(not args.dont_care or (n >> 3, n & 7) in seen)

# Each distinct L+A word supplies a shared OR term. Its exact matches
# are required. Additional matches are safe if they assert no extra bits.
# Keep all 19 opcode-only B bits specified even on unreachable states.
words = sorted({v for v, required in zip(expanded, cared) if required})
indices = {v: i for i, v in enumerate(words)}
word_count = len(words)
outputs = word_count + 19
values = []
care = []
for n, v in enumerate(expanded):
    hit = (1 << indices[v]) if cared[n] else 0
    values.append(hit | (b[n >> 3] << word_count))
    care.append((1 << outputs) - 1 if cared[n] else (0x7ffff << word_count))

# Enumerate all 3^11 cubes. Integer bitsets represent covered minterms.
# A cube may drive an output only if it intersects no cared-for zero.
nvars = 11
full = (1 << 2048) - 1
varset = [sum(1 << n for n in range(2048) if n & (1 << k)) for k in range(nvars)]
on = [sum(1 << n for n in range(2048) if (care[n] >> k) & (values[n] >> k) & 1)
      for k in range(outputs)]
off = [sum(1 << n for n in range(2048) if (care[n] >> k) & 1 and not (values[n] >> k) & 1)
       for k in range(outputs)]
# A partial word may also match any superset of its asserted bits.
# The OR plane then produces exactly the same expanded control bits.
for o, word in enumerate(words):
    off[o] = sum(1 << n for n, v in enumerate(expanded)
                 if cared[n] and word & ~v)

covers = {(0, 0): full}
valid = {}
primes = [[] for _ in range(outputs)]
for mask in sorted(range(2048), key=int.bit_count):
    if mask:
        bit = mask & -mask
        parent = mask ^ bit
        k = bit.bit_length() - 1
    val = mask
    while True:
        if mask:
            c = covers[(parent, val & parent)] & (varset[k] if val & bit else (full ^ varset[k]))
            covers[(mask, val)] = c
        else: c = full
        good = 0
        for o in range(outputs):
            if c & on[o] and not c & off[o]: good |= 1 << o
        valid[(mask, val)] = good
        dominated = 0
        m = mask
        while m:
            p = m & -m
            dominated |= valid[(mask ^ p, val & ~p)]
            m ^= p
        prime = good & ~dominated
        while prime:
            p = prime & -prime
            primes[p.bit_length()-1].append((mask, val, c))
            prime ^= p
        if val == 0: break
        val = (val - 1) & mask

# Greedy multi-output cover, preferring product terms already used.
used = set()
terms = [[] for _ in range(outputs)]
for o in sorted(range(outputs), key=lambda x: len(primes[x]), reverse=True):
    todo = on[o]
    while todo:
        best = None
        best_score = 0
        for mask, val, cov in primes[o]:
            hits = (cov & todo).bit_count()
            if not hits: continue
            # A LUT4 takes four literals, then three more per extra LUT.
            score = hits / (1 + (max(0, mask.bit_count() - 4) + 2) // 3)
            if (mask, val) in used: score *= 2
            if score > best_score:
                best_score, best = score, (mask, val, cov)
        assert best is not None
        mask, val, cov = best
        terms[o].append((mask, val))
        used.add((mask, val))
        todo &= ~cov
    # Remove redundant terms for this output.
    for term in list(reversed(terms[o])):
        other = 0
        for t in terms[o]:
            if t != term: other |= covers[t]
        if not on[o] & ~other: terms[o].remove(term)

# Verify every cover before writing RTL, including exact word coverage
# for all cared-for L+A addresses and the complete B truth table.
hit_sets = []
for o, group in enumerate(terms):
    covered = 0
    for term in group:
        covered |= covers[term]
    if (on[o] & ~covered) or (off[o] & covered):
        raise ValueError(f"incorrect cover for output {o}")
    hit_sets.append(covered)

used = sorted({t for ts in terms for t in ts})
ids = {t: i for i,t in enumerate(used)}
def lit(mask, val):
    return " & ".join(("" if val & (1 << k) else "~") + "addr[" + str(k) + "]"
                      for k in range(11) if mask & (1 << k)) or "1'b1"
lines = [MARK, "// Generated by generate_microcode_joint_lut.py.",
         "module MicroCodeJointLogic(input [7:0] IR, input [2:0] State, output [37:0] Q);",
         "  wire [10:0] addr = {IR, State};",
         f"  wire [{max(0,len(used)-1)}:0] p;"]
for i,(mask,val) in enumerate(used):
    lines.append(f"  assign p[{i}] = {lit(mask,val)};")
lines.append("  // Overlapping subsets allowed. Comments give {StateCtrl, AddrBus, R}.")
for o,ts in enumerate(terms):
    expr = " | ".join(f"p[{ids[t]}]" for t in ts) or "1'b0"
    if o < word_count:
        lines.append(f"  wire u{o} = {expr}; // {words[o]:05x}")
    else:
        lines.append(f"  assign Q[{o - word_count + 19}] = {expr};")

# Remove an OR input only if all required addresses still produce the
# original bit. Check the assembled word even when no input was removed.
required = sum(1 << n for n, keep in enumerate(cared) if keep)

def union(group):
    mask = 0
    for i in group:
        mask |= hit_sets[i]
    return mask & required

for k in range(19):
    drivers = [i for i, w in enumerate(words) if w >> k & 1]
    target = sum(1 << n for n, v in enumerate(expanded) if cared[n] and v >> k & 1)
    for i in drivers.copy():
        remaining = [j for j in drivers if i != j]
        if union(remaining) == target:
            drivers = remaining
    if union(drivers) != target:
        raise ValueError(f"incorrect assembled control bit {k}")
    expr = " | ".join(f"u{i}" for i in drivers) or "1'b0"
    lines.append(f"  assign Q[{k}] = {expr};")
reset_exp = r[0]
lines += ["endmodule",
          "module MicroCodeJointTable #(parameter USE_LOGIC_DECODE = 0)",
          " (input clk, ce, reset, input [7:0] IR, input [2:0] State, output [37:0] Mout);",
          " generate if (USE_LOGIC_DECODE) begin: joint",
          "  wire [37:0] d;",
          "  reg [18:0] expanded, flags;",
          "  MicroCodeJointLogic logic_i(IR, State, d);",
          "  always @(posedge clk) begin",
          f"   if (reset) begin expanded <= 19'h{reset_exp:05x}; flags <= 0; end",
          "   else if (ce) begin expanded <= d[18:0]; flags <= d[37:19]; end",
          "  end",
          "  wire [14:0] R = expanded[14:0];",
          "  assign Mout = {flags, expanded[18:17], R[14:13], R[12], R[11:7],",
          "                 R[6:4], expanded[16:15], R[3:2], R[1:0]};",
          " end else begin: fallback",
          "  MicroCodeTable original(clk, ce, reset, IR, State, Mout);",
          " end endgenerate", "endmodule", "// END GENERATED JOINT MICROCODE LUT", ""]
args.source.write_text(base + "\n" + "\n".join(lines), encoding="utf-8", newline="\n")
print(f"reachable {len(seen)}/2048; dont-care={args.dont_care}; words={word_count}; shared products={len(used)}")
