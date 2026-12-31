# NES Snake

A classic Snake game written in 6502 assembly for the Nintendo Entertainment System.

```
+--------------------------------+
|################################|
|#                              #|
|#       o                      #|
|#                              #|
|#                              #|
|#      ████████                #|
|#             █                #|
|#             █                #|
|################################|
+--------------------------------+
```

## Background

This project stems from my exploration of NES development and emulation back in 2020. What started as curiosity about how games worked on the 8-bit era hardware turned into a deep dive into 6502 assembly, PPU rendering, and the elegant constraints that shaped an entire generation of games.

This repository is documented and shared for anyone who shares that same curiosity — whether you're learning assembly for the first time or revisiting the fundamentals of game development on limited hardware.

## How It Works

### Architecture Overview

The NES runs on a **MOS 6502 CPU** (modified as 2A03) at 1.79 MHz with just 2KB of RAM. Graphics are handled by the **Picture Processing Unit (PPU)**, which renders tiles from pattern tables stored in CHR ROM.

This game uses:
- **Nametable rendering** for the playfield (32x30 tiles)
- **Background tiles** for snake, food, and walls (no sprites)
- **Controller polling** via memory-mapped I/O at `$4016`
- **NMI (Non-Maskable Interrupt)** driven game loop synced to 60Hz VBLANK

### Memory Map

| Address | Purpose |
|---------|---------|
| `$0000-$00FF` | Zero Page (fast access variables) |
| `$0100-$01FF` | Stack |
| `$0200-$07FF` | RAM (snake position arrays) |
| `$2000-$2007` | PPU registers |
| `$4016` | Controller input |
| `$8000-$FFFF` | PRG ROM (game code) |

### Game Logic

- Snake positions stored in X/Y coordinate arrays (max 64 segments)
- Movement updates every 8 frames (~7.5 tiles/second)
- Collision detection checks walls and self-intersection
- Food spawns using pseudo-random generation from frame counter and snake position

## Building

### Prerequisites

You'll need the **cc65** toolchain, which includes:
- `ca65` — 6502 macro assembler
- `ld65` — linker

**macOS (Homebrew):**
```bash
brew install cc65
```

**Ubuntu/Debian:**
```bash
sudo apt install cc65
```

**Windows:**

Download from [cc65.github.io](https://cc65.github.io/) or use the Windows snapshot builds.

### Compile

```bash
make
```

This produces `snake.nes` — a standard iNES ROM file.

To clean build artifacts:
```bash
make clean
```

### Run

Load `snake.nes` in any NES emulator:

| Platform | Recommended Emulators |
|----------|----------------------|
| macOS | [Nestopia UE](https://github.com/rdanbrook/nestopia), [OpenEmu](https://openemu.org/) |
| Windows | [Mesen](https://www.mesen.ca/), [FCEUX](https://fceux.com/) |
| Linux | [Nestopia UE](https://github.com/rdanbrook/nestopia), [Mesen](https://www.mesen.ca/) |
| Web | [JSNES](https://jsnes.org/) |

**macOS with Homebrew Nestopia:**
```bash
nestopia snake.nes
```

## Controls

| Button | Action |
|--------|--------|
| D-Pad | Change direction |
| Start | Restart (after game over) |

## Technical Specifications

| Property | Value |
|----------|-------|
| Mapper | NROM (Mapper 0) |
| PRG ROM | 32 KB |
| CHR ROM | 8 KB |
| Mirroring | Vertical |
| Battery | No |

## Project Structure

```
.
├── Makefile      # Build configuration
├── nes.cfg       # Memory layout for linker
├── snake.asm     # Game source code
└── snake.nes     # Compiled ROM
```

## Learning Resources

If you're interested in NES development, these resources were invaluable:

### Tutorials & Guides
- [**NES ASM Tutorial (Patater)**](https://www.patater.com/gbaguy/nesasm.htm) — Beginner-friendly introduction to NES assembly
- [**Nerdy Nights**](https://nerdy-nights.nes.science/) — Comprehensive weekly tutorial series
- [**NESdev Wiki**](https://www.nesdev.org/wiki/) — The definitive reference for NES hardware and programming

### Architecture & Hardware
- [**6502 Instruction Set**](https://www.masswerk.at/6502/6502_instruction_set.html) — Complete opcode reference
- [**Easy 6502**](https://skilldrick.github.io/easy6502/) — Interactive 6502 tutorial in the browser
- [**NES Rendering Overview**](https://www.nesdev.org/wiki/PPU_rendering) — How the PPU draws frames

### Tools
- [**cc65**](https://cc65.github.io/) — C compiler and assembler suite for 6502
- [**FCEUX Debugger**](https://fceux.com/web/help/Debug.html) — Step through code, inspect memory
- [**YY-CHR**](https://www.romhacking.net/utilities/119/) — Tile/sprite editor for NES graphics

### Community
- [**NESdev Forums**](https://forums.nesdev.org/) — Active community of homebrew developers
- [**r/nesdev**](https://www.reddit.com/r/nesdev/) — Reddit community for NES development

## License

This project is released into the public domain. Use it to learn, modify, and build your own NES games.

---

*Built with curiosity and a hex editor.*
