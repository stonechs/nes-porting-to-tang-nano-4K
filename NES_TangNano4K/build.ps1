param([string]$GowinShell = 'C:\Gowin\Gowin_V1.9.11.03_Education_x64\IDE\bin\gw_sh.exe')
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $GowinShell)) { throw "Gowin shell not found: $GowinShell" }
Push-Location $PSScriptRoot
try {
    $buildStart = Get-Date
    & $GowinShell 'NES/fpganes_4k/run_all.tcl'
    if ($LASTEXITCODE -ne 0) { throw "Gowin build failed ($LASTEXITCODE)" }
    $bitstream = Join-Path $PSScriptRoot 'NES/fpganes_4k/impl/pnr/fpganes_4k.fs'
    if (-not (Test-Path -LiteralPath $bitstream)) { throw 'Gowin did not produce fpganes_4k.fs' }
    if ((Get-Item -LiteralPath $bitstream).LastWriteTime -lt $buildStart) { throw 'Gowin bitstream was not updated by this build' }
    Write-Host "Built $bitstream"
} finally {
    Pop-Location
}
