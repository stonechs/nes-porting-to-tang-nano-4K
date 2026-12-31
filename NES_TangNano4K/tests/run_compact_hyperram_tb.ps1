param(
    [string]$ToolRoot = "$env:LOCALAPPDATA/oss-cad-suite",
    [string]$PrimLib = 'C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/simlib/gw1n/prim_sim.v'
)
$ErrorActionPreference = 'Stop'
$project = Join-Path (Split-Path -Parent $PSScriptRoot) 'NES/fpganes_4k'
$src = Join-Path (Split-Path -Parent $project) 'fpganes/src'
$out = Join-Path (& "$project/../../tools/Get-NesBuildDirectory.ps1") 'sim/compact'
New-Item -ItemType Directory -Force -Path $out | Out-Null

# Icarus 14 requires names declared before use. Move declarations in temporary
# copies only. Keep all expressions, continuous drivers and processes in place.
function Move-TestDeclarations($file, $before, $simple, $drivers) {
    $text = [IO.File]::ReadAllText("$src/$file.v")
    $prefix = ''
    foreach ($decl in $simple) {
        if ([regex]::Matches($text,[regex]::Escape($decl)).Count -ne 1) { throw "Check $decl in $file" }
        $prefix += "$decl`n  "
        $text = $text.Replace($decl,'')
    }
    foreach ($name in $drivers) {
        $pattern = "\bwire\s+$name\s*="
        if ([regex]::Matches($text,$pattern).Count -ne 1) { throw "Check $name in $file" }
        $prefix += "wire $name;`n  "
        $text = $text -creplace $pattern,"assign $name ="
    }
    if ([regex]::Matches($text,[regex]::Escape($before)).Count -ne 1) { throw "Check $before in $file" }
    [IO.File]::WriteAllText("$out/$file.v",$text.Replace($before,($prefix+$before)))
}
$oldPath = $env:Path
try {
    $env:Path = "$ToolRoot/bin;$ToolRoot/lib;$oldPath"
    & iverilog -g2012 -s mapper4k_tb -o "$out/mapper.vvp" `
        "$PSScriptRoot/mapper4k_tb.sv" "$src/mmu.v" "$src/NES4KJtagRomBridge.v"
    if ($LASTEXITCODE) { throw 'Mapper elaboration failed' }
    & vvp "$out/mapper.vvp"
    if ($LASTEXITCODE) { throw 'Mapper regression failed' }
    & iverilog -g2012 -s loader_bounds_tb -o "$out/bounds.vvp" `
        "$PSScriptRoot/loader_bounds_tb.sv" "$src/jtag_loader/jtag_user1_word_loader_ram.v"
    if ($LASTEXITCODE) { throw 'USER1 elaboration failed' }
    & vvp "$out/bounds.vvp"
    if ($LASTEXITCODE) { throw 'USER1 address test failed' }
    & iverilog -g2012 -s loader_large_bounds_tb -o "$out/large_bounds.vvp" `
        "$PSScriptRoot/loader_large_bounds_tb.sv" "$src/jtag_loader/jtag_user1_word_loader_ram.v"
    if ($LASTEXITCODE) { throw 'Large USER1 elaboration failed' }
    & vvp "$out/large_bounds.vvp"
    if ($LASTEXITCODE) { throw 'Large USER1 address test failed' }
    & iverilog -g2012 -s hdmi_audio_lfsr_tb -o "$out/audio_lfsr.vvp" `
        "$PSScriptRoot/hdmi_audio_lfsr_tb.sv" "$src/NES4KHdmiAudio.v"
    if ($LASTEXITCODE) { throw 'HDMI audio elaboration failed' }
    & vvp "$out/audio_lfsr.vvp"
    if ($LASTEXITCODE) { throw 'HDMI audio LFSR test failed' }
    $common = @("$PSScriptRoot/hyperbus_fixture.sv","$src/NES4KCompactHyperRAM.v","$src/NESClockGen.v",$PrimLib)
    & iverilog -g2012 -s compact_hyperram_tb -o "$out/phy.vvp" "$PSScriptRoot/compact_hyperram_tb.sv" @common
    if ($LASTEXITCODE) { throw 'PHY elaboration failed' }
    & vvp "$out/phy.vvp"
    if ($LASTEXITCODE) { throw 'PHY test failed' }
    Move-TestDeclarations 'cpu' 'reg [2:0] NextState' @('wire AXCarry;') @()
    Move-TestDeclarations 'ppu' 'reg [7:0] ppu_io_latch' @('reg [7:0] latched_dout;') @()
    Move-TestDeclarations 'nes' 'reg hyperram_ack_seen;' @(
        'wire [15:0] dma_aout;', 'wire pause_cpu;', 'wire dma_aout_enable;', 'wire dma_read;', 'wire txbusy,rxen,rxbusy;',
        'reg rxdten;', 'wire prg_allow, vram_a10, vram_ce, chr_allow;'
    ) @('cpu_prg_word_cache_hit','external_cpu_request','dma_bus_active','mw_int','dma_ce')
    $system = @("$PSScriptRoot/compact_nes_tb.sv","$PSScriptRoot/gowin_sp_2k_test_model.v",
        "$src/NES4KMemoryController.v","$src/NES4KJtagRomBridge.v","$out/nes.v","$out/cpu.v",
        "$out/ppu.v","$src/compat.v","$src/apu.v","$src/mmu.v","$src/MicroCode.v")
    & iverilog -g2012 -DNES_4K_TRIM -DNES_4K_FLASH -DNES_4K_COMPACT_PHY -DNES_4K_AUDIO_SLOTS -DNES_4K_DECODE_SLOT -s compact_nes_tb -o "$out/nes.vvp" @system @common
    if ($LASTEXITCODE) { throw 'System elaboration failed' }
    & vvp "$out/nes.vvp"
    if ($LASTEXITCODE) { throw 'System test failed' }
    & vvp "$out/nes.vvp" +BANKED
    if ($LASTEXITCODE) { throw 'Banked HyperRAM test failed' }
} finally {
    $env:Path = $oldPath
}
