# Tang Nano 4K NES Port

Play NES games with HDMI sound on the Sipeed Tang Nano 4K using **3,635 LUTs**. The original Tang Nano 9K project remains in this repository.

## V3.1.26

- **Video and sound** — 640×480 at 60 Hz with 48 kHz HDMI audio. Two Pulse channels, Triangle and Noise are enabled. DMC is disabled.
- **Resource use** — 3,635 LUTs and 225 ALUs, totaling 3,860/4,608 Logic. Compared with V3.1.23, this saves 351 Logic (8.3%) and 178 registers. The number of free CLS rose from 38 to 127.
- **Memory** — PRG stays in HyperRAM. Primary OAM shares a BSRAM block with the palette, and secondary OAM shares another with the TND mixer table. CHR and nametables remain on chip.
- **Verification** — 19 focused simulations passed. SRAM programming and verification passed on the board. All 73,736 bytes of the Pig payload matched on readback and CPU hold was released. Live video, sound and controls remain unconfirmed for this build.

[Download the complete V3.1.26 package](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/download/V3.1.26/NES4K_V3.1.26.zip) · [GitHub Release](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.26) · [Delivery files](NES_TangNano4K/dist/V3.1.26/README.md) · [4K project guide](NES_TangNano4K/README.md) · [Optimization record](NES_TangNano4K/docs/sprite_video_v3.1.26.md)

## Run a game

In Gowin Programmer, select **SRAM Program and Verify** and load `NES4K_V3.1.26.fs` from the complete package. From the repository root, load a Mapper 0 iNES ROM, then start the virtual controller.

```powershell
py -3 .\NES_TangNano4K\dist\V3.1.26\load_rom_user1.py D:\path\to\game.nes --channel 0
py -3 .\NES_TangNano4K\dist\V3.1.26\virtual_controller.py --channel 0
```

Arrow keys move, Z and X are A and B, Enter is Start and Space is Select. Close the controller before loading another ROM. Windows Python 3, Tkinter and Gowin's `ftd2xx.dll` are required.

Build the 4K project and run its regression suite from the repository root.

```powershell
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\build.ps1
powershell -ExecutionPolicy Bypass -File .\NES_TangNano4K\test.ps1
```

## Tang Nano 9K project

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
