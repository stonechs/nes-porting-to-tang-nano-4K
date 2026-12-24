# Tang Nano 4K NES Port

An audio-enabled NES implementation on the Sipeed Tang Nano 4K, using approximately 4K LUTs. The original Tang Nano 9K project remains in this repository.

## V3.1.23

- **Video and sound** â€” HDMI output with two Pulse channels, Triangle and Noise. DMC is disabled.
- **Resource optimization** â€” The routed design uses 3,986 LUTs and 225 ALUs, for 4,211/4,608 Logic. The V3.1.20 build used 4,497 Logic. Successive HDMI, APU and PPU optimizations reduced usage by 286 Logic.
- **Memory** â€” PRG resides in the onboard HyperRAM. CHR, nametables and secondary OAM use on-chip BSRAM. The four-channel mixer uses logic lookup tables to free a block for secondary OAM.
- **Board validation** â€” SRAM Program and Verify and full Pig ROM readback passed. The user confirmed normal operation.

[GitHub Release](https://github.com/stonechs/nes-porting-to-tang-nano-4K/releases/tag/V3.1.23) Â· [Delivery files](NES_TangNano4K/dist/V3.1.23/README.md) Â· [4K project guide](NES_TangNano4K/README.md) Â· [Optimization record](NES_TangNano4K/docs/ppu_oam_area_v3.1.23.md)

## Run a game

Download `NES4K_V3.1.23.fs` from the release and program the board with Gowin Programmer using **SRAM Program and Verify**. From the repository root, load a Mapper 0 iNES ROM, then start the virtual controller.

```powershell
py -3 .\NES_TangNano4K\dist\V3.1.23\load_rom_user1.py D:\path\to\game.nes --channel 0
py -3 .\NES_TangNano4K\dist\V3.1.23\virtual_controller.py --channel 0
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
Tang-Nano-9K‚Åo—ˆ‚é–‚ğFX‚â‚Á‚ÄŒ©‚½
<br>
à–¾‚ÍQiita‚É‹LÚB 
<br>
<br>
1.[Tang-Nano-9K‚ÅBasic‚ğ“®‚©‚·](https://qiita.com/hi631/items/9c0428a3f046c7b1db47)
<br>
2.[Tang-Nano-9K‚Å(¡X)CPM80‚ğ“®‚©‚·](https://qiita.com/hi631/items/cffb0329c0eb778cff21)
<br>
3.[Tang-Nano-9K‚Å(¡X)CP/M-68K‚ğ“®‚©‚·](https://qiita.com/hi631/items/dd2eb4f89e73a66f532f)
<br>
4.[Tang-Nano-9K‚ğg‚¢“|‚µ‚ÄAƒƒ“ƒ`ƒbƒv‚Å(¡X)DOS‚ğ“®‚©‚·](https://qiita.com/hi631/items/8b847f3415743b602766)
<br>
5.[Tang-Nano-9K‚ğg‚¢“|‚µ‚ÄAƒƒ“ƒ`ƒbƒv‚Å(¡X)‚m‚d‚r‚ğ“®‚©‚·](https://qiita.com/hi631/items/27330b1d433ea947a13d)
<br>
6.[Tang-Nano-9K‚Å“®‚­‚m‚d‚r‚ÉAƒQ[ƒ€ƒpƒbƒh‚ğUSB‚ÅŒq‚®](https://qiita.com/hi631/items/4f263ca676e4be14b9f8)
<br>
7.[Tang-Nano-9K‚Å“®‚­‚m‚d‚r‚ÌCHR.ROM‚ÌDRAM‰»‚µA‘å—e—ÊƒJ[ƒgƒŠƒbƒW‚ª“®‚­‚æ‚¤‚É‚·‚é](https://qiita.com/hi631/items/e171fe63a5e93fd410f8)
<br>
8.[Tang-Nano-9K‚Å“®ì‚·‚é‚m‚d‚r‚Ì‰¹ºHDMIo—Í‰»‚ÆSDƒJ[ƒh‹N“®](https://qiita.com/hi631/items/7079518a6d49ee9f7b21)
<br>
<br>
CP/M-68K
![cpm68k_tn9k_68k.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/04bb533a-64a9-0db2-2c0f-77b1332238f6.jpeg)
![Image2.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ff26e75b-a2c7-96b1-a79f-c0a3e1f35949.jpeg)
<br>
DOS
![dos_ŠOŠÏ.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/81a0ebfa-e9f2-d781-0b1c-865803d10830.jpeg)
![turboc.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/c19e357a-5f68-42fd-7972-9b0480a0034c.jpeg)
<br>
NES
![ukp_‘S‘Ì.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/435c4344-4c81-e7c0-7587-43263bf0ed56.jpeg)
![nes-dq+m.jpg](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/159764/ac3194fa-8cd1-27ce-225a-1ec7147433b2.jpeg)
