param(
    [string]$ToolRoot = "$env:LOCALAPPDATA/oss-cad-suite",
    [string]$PrimLib = 'C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/simlib/gw1n/prim_sim.v'
)
$ErrorActionPreference = 'Stop'
$project = Join-Path (Split-Path -Parent $PSScriptRoot) 'NES/fpganes_4k'
$cpu = Join-Path (Split-Path -Parent $project) 'fpganes/src/cpu.v'
$out = Join-Path (& "$project/../../tools/Get-NesBuildDirectory.ps1") 'sim/cpu_gowin_addsub'
New-Item -ItemType Directory -Force $out | Out-Null
$oldPath = $env:Path
try {
    $env:Path = "$ToolRoot/bin;$ToolRoot/lib;$oldPath"
    & iverilog -g2012 -DNES_4K_TRIM -s cpu_gowin_addsub_tb -o "$out/addsub.vvp" `
        "$PSScriptRoot/cpu_gowin_addsub_tb.sv" $cpu $PrimLib
    if ($LASTEXITCODE) { throw 'Gowin ADDSUB elaboration failed' }
    & vvp "$out/addsub.vvp"
    if ($LASTEXITCODE) { throw 'Gowin ADDSUB test failed' }
} finally {
    $env:Path = $oldPath
}
