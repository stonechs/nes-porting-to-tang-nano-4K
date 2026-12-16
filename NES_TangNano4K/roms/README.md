# Local ROM files

ROM images in this directory are local test assets and are ignored by Git.

- `mario.NES` is the standard 40,976-byte iNES image.
- `mario.payload.bin` is the 73,736-byte USER1 payload prepared for this project. Its PRG bytes occupy the first 64 KiB (the 32 KiB image is mirrored), and CHR data begins at offset `0x10000`.

Load the prepared image after programming the V2.0.7 SRAM bitstream:

```powershell
py -3 .\NES_TangNano4K\dist\V2.0.7\load_rom_user1.py .\NES_TangNano4K\roms\mario.payload.bin --channel 0
```
