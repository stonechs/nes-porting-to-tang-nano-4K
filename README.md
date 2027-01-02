| **English** | [简体中文](./README.zh-CN.md) |
| :---: | :---: |

# NES on Tang Nano 4K

**[▶ Online Demo](https://stonechs.github.io/nes-porting-to-tang-nano-4K/)** · Watch Pig, Mario and Balloon Fight with sound.

Play NES games on a Sipeed Tang Nano 4K with **640×480 HDMI video and 48 kHz audio**. The FPGA runs the 6502, PPU, four audio channels, HyperRAM controller and JTAG loader together. Save the FPGA configuration and games to Flash to play with the two onboard buttons, or connect a PC and use your keyboard.

[Download V3.1.56](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.56/NES4K_V3.1.56.zip) · [Release notes](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.56) · [Run a game](#run-a-game) · [4K project guide](NES_TangNano4K/README.md) · [Retrospective](NES_TangNano4K/docs/NES_TangNano4K_development_retrospective.en.md) · [Original 9K project](#tang-nano-9k-project)

## Gameplay with sound

| `pig.nes` | `mario.nes` | `balloon.nes` |
| :---: | :---: | :---: |
| [![Pig in a basket beside a cliff as wolves float up on balloons](NES_TangNano4K/docs/screenshots/pig.png)](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/pig.mp4) | [![Mario approaching a Goomba and question blocks in World 1-1](NES_TangNano4K/docs/screenshots/mario.png)](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/mario.mp4) | [![Balloon Fight with three airborne opponents over the first island](NES_TangNano4K/docs/screenshots/balloon.png)](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/balloon.mp4) |
| [▶ 18 s](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/pig.mp4) · [Screenshot](NES_TangNano4K/docs/screenshots/pig.png) | [▶ 15 s](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/mario.mp4) · [Screenshot](NES_TangNano4K/docs/screenshots/mario.png) | [▶ 17 s](https://stonechs.github.io/nes-porting-to-tang-nano-4K/videos/balloon.mp4) · [Screenshot](NES_TangNano4K/docs/screenshots/balloon.png) |

Click a screenshot to open the clip in your browser, or [watch all three clips on one page](https://stonechs.github.io/nes-porting-to-tang-nano-4K/). For offline playback, open `NES_TangNano4K/docs/videos/index.html` in a local checkout.

We captured each game over HDMI on a Tang Nano 4K running the **V3.1.40 build**. All three ROMs passed full JTAG readback.

## Contra · Stage 1 — Jungle

![Contra's first stage on the Tang Nano 4K, with the player on a jungle ledge above the water](NES_TangNano4K/docs/screenshots/contra.png)

Captured over HDMI on **V3.1.51** after loading Contra from the board’s external Flash. The game uses Mapper 2 (UxROM) with 128 KiB of PRG ROM and 8 KiB of CHR RAM. [Board test results](NES_TangNano4K/report/jtag_meta_v3.1.51.md)

## Run a game

**V3.1.56 includes the board-tested V3.1.55 bitstream and an updated Windows controller.** If you already run V3.1.55, only the controller scripts need updating. Use the bundled `nes_flash.py` to load games. Loaders from V3.1.49 and earlier use incompatible addresses. No game ROMs are included.

Supply an iNES game for Mapper 0 (NROM), Mapper 1 (MMC1 with CHR RAM) or Mapper 2 (UxROM with CHR RAM). See the [package guide](NES_TangNano4K/dist/V3.1.56/README.md) for ROM sizes and Flash commands.

1. Connect the board to a Windows PC over USB and a display over HDMI. Install Python 3.12 with Tkinter and Gowin Programmer.
2. Extract the full ZIP into a new folder. In Gowin Programmer, run **SRAM Program and Verify** on `NES4K_V3.1.55.fs`, then release the JTAG connection.
3. Open PowerShell in the extracted folder. Replace the ROM path below, load the game and start the controller.

```powershell
py -3.12 .\nes_flash.py load "D:\path\game.nes"
py -3.12 .\virtual_controller.py
```

To save the game to external Flash, replace `load` with `install`. Close the controller before downloading. For a custom DLL path, add `--ftd2xx "D:\path\ftd2xx.dll"` before `load` or `install`, and at the end of the controller command.

You can also double-click `virtual_controller.pyw` to open the controller without a console. Keep it beside `virtual_controller.py`. Keep the controller window in focus. Use the **arrow keys** to move, **Z** for A, **X** for B, **Enter** for Start and **Space** for Select. Losing focus releases all buttons. Close the controller before switching games, then rerun the two commands. You can keep the FPGA configured between games.

### Onboard controls and standalone boot

Hold the board component side up with USB-C at the top. **Double-tap and hold to move in the current direction. Triple-tap to reverse it.** For example, triple-tap the right button to move down, then double-tap and hold it to move down again. Hold the left button for 3 seconds to launch the selected game.

| Gesture | Left button | Right button |
|---|---|---|
| Tap | A | B |
| Double-tap and hold | Horizontal, initially left | Vertical, initially up |
| Triple-tap | Reverse left/right | Reverse up/down |
| Single hold for 3 seconds | Start | Select |

Hold both onboard buttons for **10 seconds** to reset to the menu. In the menu, press **A+B** (Z+X) to request deletion. Check the slot number, release all buttons, then press and release A alone to permanently delete the game. B cancels. Holding both buttons to reset cannot confirm deletion.

For standalone boot, use **embFlash Erase,Program,Verify** in Gowin Programmer with `NES4K_V3.1.55.fs`. This replaces the existing FPGA configuration. Install games separately in external Flash with `nes_flash.py install`. [Board verification](NES_TangNano4K/report/pad_gestures_v3.1.55.md#实板验证) · [Package guide](NES_TangNano4K/dist/V3.1.56/README.md)

## How the NES fits on the 4K

Read the [development retrospective](NES_TangNano4K/docs/NES_TangNano4K_development_retrospective.en.md) ([简体中文](NES_TangNano4K/docs/NES_TangNano4K_development_retrospective.md)) for the porting history, board captures and resource breakdown.

This port builds on [hi631's Tang Nano 9K project](https://github.com/hi631/tang-nano-9K) and Ludvig Strigeus's fpganes core. The 4K design replaces the 9K board's PSRAM interface with a HyperRAM controller and uses JTAG for both ROM loading and input. Two pulse channels, triangle and noise feed the same 16-bit PCM mix to both HDMI channels. DMC is disabled.

With four-channel audio enabled, **post-route Logic fell 38.0%** between V3.1.19 and V3.1.40. The latter uses 2,704 LUTs and 111 ALUs on the GW1NSR-4C.

| Build | Logic / 4,608 | BSRAM / 10 | Milestone |
|---|---:|---:|---|
| [V3.1.55](NES_TangNano4K/report/pad_gestures_v3.1.55.md) | 3,182 | 10 | Shared 6502 microcode decoder and two-button controls. This bitstream ships with V3.1.56. |
| [V3.1.51](NES_TangNano4K/report/jtag_meta_v3.1.51.md) | 3,116 | 10 | Flash menu, MMC1 and UxROM support, 22-bit JTAG word addresses |
| [V3.1.40](NES_TangNano4K/report/jtag_sampling_v3.1.40.md) | 2,815 | 9 | Mainline RTL from `61006f4` with optimized CPU decode and two-stage USER1 sampling |
| [V3.1.36](NES_TangNano4K/docs/project_status.md) | 2,881 | 9 | Previous mainline RTL at `401385e` |
| [V3.1.31](NES_TangNano4K/report/microcode_joint_v3.1.31.md) | 2,972 | 9 | Release build trades logic for one free BSRAM |
| [V3.1.29](NES_TangNano4K/report/area_v3.1.29.md) | 2,803 | 10 | Shared audio arithmetic and lookup slots |
| [V3.1.28](NES_TangNano4K/report/compact_hyperram_v3.1.28.md) | 3,142 | 10 | Single-word HyperRAM controller |
| [V3.1.19](NES_TangNano4K/report/black_screen_nrom_v3.1.19.md) | 4,543 | 10 | NROM with HDMI audio |

- **Memory traffic.** The 8-bit CPU reads from a cached 32-bit PRG word. The controller transfers one aligned word per request. Keeping CHR and nametables on chip lets the PPU fetch graphics without waiting for HyperRAM.
- **Shared memory and arithmetic.** Each CPU cycle spans three PPU dots. One RAM read slot per dot serves sprite evaluation. The other rotates through opcode decode and two audio mixing tables. Four independent audio channels take turns using one update circuit.
- **Video and audio.** A [two-line buffer](NES_TangNano4K/report/sprite_video_v3.1.26.md) maps 256×240 to 640×480. The [HDMI packet scheduler](NES_TangNano4K/report/hdmi_area_v3.1.20.md) stores four stereo samples and stages the next sample while the previous packet finishes.
- **CPU microcode.** The decoder simplifies 933 unreachable combinations out of 2,048 opcode and microstep pairs. [Sharing repeated control words](NES_TangNano4K/report/cpu_area_v3.1.32.md) recovered much of the logic spent freeing a BSRAM.

## Build and test

Run these commands from the repository root. The FPGA build uses Gowin EDA V1.9.11.03 Education. The scripts build and test the checked-out sources. Use the packaged bitstream to reproduce the release.

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

Build and simulation outputs go to `NES_TangNano4K/build/<version>/`. The [build guide](NES_TangNano4K/README.md) lists the generated Gowin project and bitstream paths.

---

## Tang Nano 9K project

The articles and screenshots below highlight the **main achievements of [hi631’s upstream Tang Nano 9K project](https://github.com/hi631/tang-nano-9K)**. On the 9K, hi631 ran BASIC, CP/M and DOS, and added USB gamepad support, HDMI audio and SD card boot to the NES implementation that formed the basis of this 4K port.

### Qiita articles

The articles are in Japanese. English titles are listed first, followed by the original titles.

1. [Run Basic with Tang-Nano-9K](https://qiita.com/hi631/items/9c0428a3f046c7b1db47)
2. [Running CPM80 (now) with Tang-Nano-9K](https://qiita.com/hi631/items/cffb0329c0eb778cff21)
3. [Run CP/M-68K (now) with Tang-Nano-9K](https://qiita.com/hi631/items/dd2eb4f89e73a66f532f)
4. [Using Tang-Nano-9K to run DOS with one chip](https://qiita.com/hi631/items/8b847f3415743b602766)
5. [Using the Tang-Nano-9K to run NES with a single chip](https://qiita.com/hi631/items/27330b1d433ea947a13d)
6. [Connect gamepad to NES running Tang-Nano-9K via USB](https://qiita.com/hi631/items/4f263ca676e4be14b9f8)
7. [Make NES CHR.ROM that runs on Tang-Nano-9K into DRAM so that large-capacity cartridges can run](https://qiita.com/hi631/items/e171fe63a5e93fd410f8)
8. [NES audio HDMI output and SD card activation that works with Tang-Nano-9K](https://qiita.com/hi631/items/7079518a6d49ee9f7b21)

### 日本語の原題

1. [Tang-Nano-9KでBasicを動かす](https://qiita.com/hi631/items/9c0428a3f046c7b1db47)
2. [Tang-Nano-9Kで(今更)CPM80を動かす](https://qiita.com/hi631/items/cffb0329c0eb778cff21)
3. [Tang-Nano-9Kで(今更)CP/M-68Kを動かす](https://qiita.com/hi631/items/dd2eb4f89e73a66f532f)
4. [Tang-Nano-9Kを使い倒して、ワンチップで(今更)DOSを動かす](https://qiita.com/hi631/items/8b847f3415743b602766)
5. [Tang-Nano-9Kを使い倒して、ワンチップで(今更)ＮＥＳを動かす](https://qiita.com/hi631/items/27330b1d433ea947a13d)
6. [Tang-Nano-9Kで動くＮＥＳに、ゲームパッドをUSBで繋ぐ](https://qiita.com/hi631/items/4f263ca676e4be14b9f8)
7. [Tang-Nano-9Kで動くＮＥＳのCHR.ROMのDRAM化し、大容量カートリッジが動くようにする](https://qiita.com/hi631/items/e171fe63a5e93fd410f8)
8. [Tang-Nano-9Kで動作するＮＥＳの音声HDMI出力化とSDカード起動](https://qiita.com/hi631/items/7079518a6d49ee9f7b21)

### CP/M-68K

![cpm68k_tn9k_68k.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/04bb533a-64a9-0db2-2c0f-77b1332238f6.jpeg)
![Image2.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ff26e75b-a2c7-96b1-a79f-c0a3e1f35949.jpeg)

### DOS

![dos_外観.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/81a0ebfa-e9f2-d781-0b1c-865803d10830.jpeg)
![turboc.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/c19e357a-5f68-42fd-7972-9b0480a0034c.jpeg)

### NES

![ukp_全体.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/435c4344-4c81-e7c0-7587-43263bf0ed56.jpeg)
![nes-dq+m.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ac3194fa-8cd1-27ce-225a-1ec7147433b2.jpeg)
