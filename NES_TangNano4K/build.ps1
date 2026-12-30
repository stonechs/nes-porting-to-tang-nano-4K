param([string]$GowinShell = 'C:\Gowin\Gowin_V1.9.11.03_Education_x64\IDE\bin\gw_sh.exe')
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $GowinShell)) { throw "Gowin shell not found: $GowinShell" }
$outputDir = & "$PSScriptRoot/tools/Get-NesBuildDirectory.ps1"
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
$GowinShell = (Resolve-Path -LiteralPath $GowinShell).Path
Push-Location $outputDir
try {
    $buildStart = Get-Date
    & $GowinShell "$PSScriptRoot/NES/fpganes_4k/run_all.tcl"
    if ($LASTEXITCODE -ne 0) { throw "Gowin build failed ($LASTEXITCODE)" }
    $bitstream = Join-Path $outputDir 'impl/pnr/NES4K.fs'
    if (-not (Test-Path -LiteralPath $bitstream)) { throw 'Gowin did not produce NES4K.fs' }
    if ((Get-Item -LiteralPath $bitstream).LastWriteTime -lt $buildStart) { throw 'Gowin bitstream was not updated by this build' }
    Write-Host "Built $bitstream"
} finally {
    Pop-Location
}
