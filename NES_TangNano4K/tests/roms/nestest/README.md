# nestest CPU test asset

- Author: Kevin Horton (`kevtris`), 2004.
- Purpose: NES CPU functional tests; the original description says it checks nearly every combination of flags, instructions and registers, including zero-page wrapping.
- Source repository: `https://github.com/christopherpow/nes-test-roms`, pinned at commit `95d8f621ae55cee0d09b91519a8989ae0e64753b`.
- Files: `nestest.nes` and its matching Nintendulator-generated `nestest.log`; `nestest.txt` is the upstream test description.
- The test collection documents this specific ROM and reference log as public domain: `https://github.com/IlyaasK/nes-eval/blob/main/corpus/roms/test/LICENSES-RustyNES-tests.md`.

SHA-256:

| File | SHA-256 |
| --- | --- |
| `nestest.nes` | `F67D55FD6B3CF0BAD1CC85F1DF0D739C65B53E79CECB7FEA8F77EC0EADAB0004` |
| `nestest.log` | `442C4DD5539C7E88B3FD73C7B732A7EADBD22B47C2CD9E58397EF147F64F6F8F` |

`prepare_nestest.py` maps the single 16 KiB NROM PRG bank at `$8000` and `$C000`, changes the reset vector only in the generated simulation image to enter automation mode at `$C000`, and extracts the first 5,003 official-opcode trace rows. The original ROM remains unchanged. The CPU test compares PC/A/X/Y/P/SP before each instruction, then verifies the ROM's result bytes `$0002` and `$0003` are both zero. Illegal-opcode trace rows are excluded from the golden comparison.
