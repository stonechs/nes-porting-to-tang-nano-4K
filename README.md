## Tang Nano 4K NES Port

This repository also contains a separate NES port for the Sipeed Tang Nano 4K. The original Tang Nano 9K project remains in the repository root.

- Project directory: [`NES_TangNano4K/`](NES_TangNano4K/README.md)
- FPGA target: Gowin GW1NSR-4C.
- V2 architecture: PRG data is stored in onboard HyperRAM; CHR and nametable memory use on-chip BSRAM. The NES PPU clock is derived from the 75 MHz HyperRAM user clock by an integer divide-by-14 (about 5.357 MHz). Nametable BSRAM is sampled on the falling PPU edge and read by the PPU on the rising edge.
## Load a ROM

First program `NES4K_V2.0.7.fs` to FPGA SRAM with Gowin Programmer using **SRAM Program and Verify** (operation index 4). The ROM loader does not program FPGA configuration Flash.

The V2.0.8 USER1 loader accepts standard Mapper 0 `.nes` files or prepared `.bin` payloads. From the repository root, run:

```powershell
py -3 .\NES_TangNano4K\dist\V2.0.8\load_rom_user1.py D:\path\to\game.nes --channel 0
```

Replace the example path with your iNES ROM. Mapper 0 supports 16/32 KiB PRG and 0/8 KiB CHR. NES 2.0, trainers and four-screen mirroring are unsupported. On success, the script reports a full USER1 readback comparison. Use `--ftd2xx <path>` if the default Gowin Programmer `ftd2xx.dll` path is not available.

V2.0.8 is a PC-side tool update. It uses the unchanged V2.0.7 FPGA bitstream. Download the [V2.0.8 tool bundle](NES_TangNano4K/dist/V2.0.8/NES4K_V2.0.8_bundle.zip) or see the [tool guide](NES_TangNano4K/dist/V2.0.8/README.md).

The loader checks the iNES header and file length before connecting, builds the USER1 PRG/CHR layout and valid marker, then writes and verifies the payload. Load the ROM before opening the controller window.

## Use the keyboard virtual controller

Run the controller from the repository root:

```powershell
py -3 .\NES_TangNano4K\dist\V2.0.8\virtual_controller.py --channel 0
```

With the window focused, arrow keys control directions, Z is A, X is B, Enter is Start, and Space is Select. Losing focus or closing the window sends all buttons released. The loader and controller share the JTAG channel, so close the controller before loading another ROM. Windows Python 3 with Tkinter and Gowin Programmer `ftd2xx.dll` are required.
- Latest candidate: [Tang Nano 4K NES V2.0.7 release](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V2.0.7). The release includes the `.fs` bitstream and a ZIP bundle of the loader, virtual controller, and support modules.

Build and run the focused regression suite from the repository root with Gowin EDA V1.9.11.03 Education and the project's Verilator toolchain:

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

V2.0.7 passed SRAM Program and Verify on a Tang Nano 4K, and the Mario USER1 payload passed full readback. The display check for the final columns is pending. Static timing is not signed off; the report still lists 985 setup and 19 hold violated endpoints. See [`NES_TangNano4K/BUILD_VERIFICATION.md`](NES_TangNano4K/BUILD_VERIFICATION.md) for the detailed validation record.

I tried various things that can be done with Tang-Nano-9K
<br>
The explanation is described in Qiita. (Japanese)
<br>
<br>
1.[Run Basic with Tang-Nano-9K](https://qiita.com/hi631/items/9c0428a3f046c7b1db47)
<br>
2.[Running CPM80 (now) with Tang-Nano-9K](https://qiita.com/hi631/items/cffb0329c0eb778cff21)
<br>
3.[Run CP/M-68K (now) with Tang-Nano-9K](https://qiita.com/hi631/items/dd2eb4f89e73a66f532f)
<br>
4.[Using Tang-Nano-9K to run DOS with one chip](https://qiita.com/hi631/items/8b847f3415743b602766)
<br>
5.[Using the Tang-Nano-9K to run NES with a single chip](https://qiita.com/hi631/items/27330b1d433ea947a13d)
<br>
6.[Connect gamepad to NES running Tang-Nano-9K via USB](https://qiita.com/hi631/items/4f263ca676e4be14b9f8)
<br>
7.[Make NES CHR.ROM that runs on Tang-Nano-9K into DRAM so that large-capacity cartridges can run](https://qiita.com/hi631/items/e171fe63a5e93fd410f8)
<br>
8.[NES audio HDMI output and SD card activation that works with Tang-Nano-9K](https://qiita.com/hi631/items/7079518a6d49ee9f7b21)
<br>
<br>
Tang-Nano-9Kで出来る事を色々やって見た
<br>
説明はQiitaに記載。 
<br>
<br>
1.[Tang-Nano-9KでBasicを動かす](https://qiita.com/hi631/items/9c0428a3f046c7b1db47)
<br>
2.[Tang-Nano-9Kで(今更)CPM80を動かす](https://qiita.com/hi631/items/cffb0329c0eb778cff21)
<br>
3.[Tang-Nano-9Kで(今更)CP/M-68Kを動かす](https://qiita.com/hi631/items/dd2eb4f89e73a66f532f)
<br>
4.[Tang-Nano-9Kを使い倒して、ワンチップで(今更)DOSを動かす](https://qiita.com/hi631/items/8b847f3415743b602766)
<br>
5.[Tang-Nano-9Kを使い倒して、ワンチップで(今更)ＮＥＳを動かす](https://qiita.com/hi631/items/27330b1d433ea947a13d)
<br>
6.[Tang-Nano-9Kで動くＮＥＳに、ゲームパッドをUSBで繋ぐ](https://qiita.com/hi631/items/4f263ca676e4be14b9f8)
<br>
7.[Tang-Nano-9Kで動くＮＥＳのCHR.ROMのDRAM化し、大容量カートリッジが動くようにする](https://qiita.com/hi631/items/e171fe63a5e93fd410f8)
<br>
8.[Tang-Nano-9Kで動作するＮＥＳの音声HDMI出力化とSDカード起動](https://qiita.com/hi631/items/7079518a6d49ee9f7b21)
<br>
<br>
CP/M-68K
![cpm68k_tn9k_68k.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/04bb533a-64a9-0db2-2c0f-77b1332238f6.jpeg)
![Image2.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ff26e75b-a2c7-96b1-a79f-c0a3e1f35949.jpeg)
<br>
DOS
![dos_外観.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/81a0ebfa-e9f2-d781-0b1c-865803d10830.jpeg)
![turboc.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/c19e357a-5f68-42fd-7972-9b0480a0034c.jpeg)
<br>
NES
![ukp_全体.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/435c4344-4c81-e7c0-7587-43263bf0ed56.jpeg)
![nes-dq+m.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ac3194fa-8cd1-27ce-225a-1ec7147433b2.jpeg)
