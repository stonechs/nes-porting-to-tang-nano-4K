#!/usr/bin/env python3
"""Prepare a deterministic 64 KiB CPU image and official-opcode golden trace."""

from __future__ import annotations

import argparse
import re
from pathlib import Path


TRACE_RE = re.compile(
    r"^([0-9A-Fa-f]{4})\s+.*?\bA:([0-9A-Fa-f]{2})"
    r"\s+X:([0-9A-Fa-f]{2})\s+Y:([0-9A-Fa-f]{2})"
    r"\s+P:([0-9A-Fa-f]{2})\s+SP:([0-9A-Fa-f]{2})"
)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--rom", type=Path, required=True)
    parser.add_argument("--log", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    rom = args.rom.read_bytes()
    if len(rom) != 16 + 16_384 + 8_192 or rom[:4] != b"NES\x1a":
        raise SystemExit(f"unexpected nestest iNES image size/header: {len(rom)} bytes")
    if rom[4] != 1 or rom[5] != 1 or (rom[6] >> 4) != 0 or (rom[7] >> 4) != 0:
        raise SystemExit("expected Mapper 0 with one 16 KiB PRG bank and one 8 KiB CHR bank")

    prg = rom[16 : 16 + 16_384]
    memory = bytearray(65_536)
    memory[0x8000:0xC000] = prg
    memory[0xC000:0x10000] = prg
    # Automation mode starts at $C000 rather than the ROM reset vector $C004.
    memory[0xFFFC:0xFFFE] = b"\x00\xC0"

    trace: list[str] = []
    first_illegal_line = None
    for line_number, line in enumerate(args.log.read_text(encoding="ascii").splitlines(), 1):
        if re.search(r"\s\*\w", line):
            first_illegal_line = line_number
            break
        match = TRACE_RE.match(line)
        if match:
            pc, a, x, y, p, sp = match.groups()
            trace.append(f"{pc}{a}{x}{y}{p}{sp}")

    if first_illegal_line is None or len(trace) != 5_003:
        raise SystemExit(
            f"unexpected reference trace boundary: {len(trace)} official entries, "
            f"first illegal line={first_illegal_line}"
        )
    if trace[0] != "C00000000024FD" or trace[-1][:4] != "C6BC":
        raise SystemExit(f"unexpected trace endpoints: {trace[0]} .. {trace[-1]}")

    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "nestest_memory.hex").write_text(
        "\n".join(f"{value:02X}" for value in memory) + "\n", encoding="ascii"
    )
    (args.out / "nestest_trace.hex").write_text("\n".join(trace) + "\n", encoding="ascii")
    print(
        f"Prepared Mapper 0 image: PRG={len(prg)} bytes mirrored at $8000/$C000; "
        f"official trace entries={len(trace)}; final official PC={trace[-1][:4]}"
    )


if __name__ == "__main__":
    main()
