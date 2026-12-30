param(
    [string]$ToolRoot = "$env:LOCALAPPDATA/oss-cad-suite",
    [string]$PrimLib = 'C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/simlib/gw1n/prim_sim.v'
)
$ErrorActionPreference = 'Stop'
$project = Join-Path (Split-Path -Parent $PSScriptRoot) 'NES/fpganes_4k'
$src = Join-Path (Split-Path -Parent $project) 'fpganes/src'
$out = Join-Path (& "$project/../../tools/Get-NesBuildDirectory.ps1") 'sim/slots'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$oldPath = $env:Path
try {
    $env:Path = "$ToolRoot/bin;$ToolRoot/lib;$oldPath"
    & iverilog -g2012 -DNES_4K_AUDIO_SLOTS -DNES_4K_DECODE_SLOT -s apu_slots_tb -o "$out/slots.vvp" `
        "$PSScriptRoot/apu_slots_tb.sv" "$src/apu.v" "$src/nes.v" "$src/MicroCode.v" "$src/NESClockGen.v" $PrimLib
    if ($LASTEXITCODE) { throw 'Slot elaboration failed' }
    & vvp "$out/slots.vvp"
    if ($LASTEXITCODE) { throw 'APU comparison failed' }
} finally {
    $env:Path = $oldPath
}
