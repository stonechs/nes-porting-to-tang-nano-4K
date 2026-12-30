$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$repoRoot = Split-Path -Parent (Split-Path -Parent $projectRoot)
$toolRoot = Join-Path $env:LOCALAPPDATA 'oss-cad-suite'
$verilator = Join-Path $toolRoot 'bin\verilator_bin.exe'
$verilatorRoot = Join-Path $toolRoot 'share\verilator'
$vswhere = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path $verilator)) { throw "Verilator not found: $verilator" }
if (-not (Test-Path $verilatorRoot)) { throw "Verilator runtime not found: $verilatorRoot" }
if (-not (Test-Path $vswhere)) { throw "Visual Studio vswhere.exe not found: $vswhere" }
$vsPath = (& $vswhere -latest -products '*' -property installationPath | Select-Object -First 1)
if (-not $vsPath) { throw 'Visual Studio C++ Build Tools installation not found.' }
$vsDevCmd = Join-Path $vsPath 'Common7\Tools\VsDevCmd.bat'
if (-not (Test-Path $vsDevCmd)) { throw "VsDevCmd.bat not found: $vsDevCmd" }

$runId = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$buildDir = Join-Path (& "$repoRoot/tools/Get-NesBuildDirectory.ps1") ("sim/chr_write_permission_" + $runId)
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$env:VERILATOR_ROOT = $verilatorRoot
$rtl = @(
    (Join-Path $PSScriptRoot 'chr_write_permission_tb.sv'),
    (Join-Path $PSScriptRoot 'gowin_sp_2k_test_model.v'),
    (Join-Path $PSScriptRoot 'gowin_hyperram_local_test_stub.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\NES4KMemoryController.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\NESClockGen.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\nes.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\compat.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\cpu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\ppu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\apu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\mmu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\MicroCode.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\rs232c_tx_rx.v')
)
& $verilator --cc --exe --main --timing -DNES_4K_ENABLE_DIAGNOSTICS -Wno-fatal -Wno-WIDTHEXPAND --top-module chr_write_permission_tb --Mdir $buildDir @rtl
if ($LASTEXITCODE -ne 0) { throw "Verilator elaboration failed ($LASTEXITCODE)" }

$timeShim = Join-Path $buildDir 'sc_time_stamp.cpp'
Set-Content -LiteralPath $timeShim -Value 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
$exe = Join-Path $buildDir 'chr_write_permission_tb.exe'
$cppFiles = @(Get-ChildItem -LiteralPath $buildDir -Filter '*.cpp' | ForEach-Object { '"' + $_.FullName + '"' })
$runtime = Join-Path $verilatorRoot 'include'
$compile = 'call "' + $vsDevCmd + '" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"' + $buildDir + '" /I"' + $runtime + '" /I"' + (Join-Path $runtime 'vltstd') + '" ' + ($cppFiles -join ' ') + ' "' + (Join-Path $runtime 'verilated.cpp') + '" "' + (Join-Path $runtime 'verilated_timing.cpp') + '" "' + (Join-Path $runtime 'verilated_threads.cpp') + '" /Fe:"' + $exe + '" /link /SUBSYSTEM:CONSOLE && "' + $exe + '"'
Push-Location $buildDir
try {
    & $env:ComSpec /d /c $compile
} finally {
    Pop-Location
}
if ($LASTEXITCODE -ne 0) { throw "CHR write permission test failed ($LASTEXITCODE)" }
& $exe +ram
if ($LASTEXITCODE -ne 0) { throw "CHR RAM write permission test failed ($LASTEXITCODE)" }
