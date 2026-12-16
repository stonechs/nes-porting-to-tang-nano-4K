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

$rom = Join-Path $repoRoot 'dist\V1.0.11\rom_tests\sprite_overflow_01_basics.nes'
$romBytes = [System.IO.File]::ReadAllBytes($rom)
if ($romBytes.Length -ne 16400 -or $romBytes[0] -ne 0x4e -or $romBytes[1] -ne 0x45 -or $romBytes[2] -ne 0x53 -or $romBytes[4] -ne 1) {
    throw "Unexpected NROM test ROM header/size: $($romBytes.Length) bytes"
}

$buildRoot = Join-Path $projectRoot 'impl\sim\sprite_overflow_prg_ab'
New-Item -ItemType Directory -Force -Path $buildRoot | Out-Null
$version = (Get-Content (Join-Path $repoRoot 'VERSION') -Raw).Trim()
$distDir = Join-Path $repoRoot "dist\$version"
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$hex = Join-Path $buildRoot 'sprite_overflow_prg.hex'
$lines = for ($i = 16; $i -lt 16 + 16384; $i++) { $romBytes[$i].ToString('x2') }
[System.IO.File]::WriteAllLines($hex, $lines, [System.Text.Encoding]::ASCII)

$env:VERILATOR_ROOT = $verilatorRoot
$rtl = @(
    (Join-Path $PSScriptRoot 'sprite_overflow_prg_ab_tb.sv'),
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

foreach ($mode in 0,1) {
    $buildDir = Join-Path $buildRoot "mode_$mode"
    New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
    & $verilator --cc --exe --main --timing -DNES_4K_ENABLE_DIAGNOSTICS -Wno-fatal -Wno-WIDTHEXPAND -Wno-PINMISSING --top-module sprite_overflow_prg_ab_tb --Mdir $buildDir "-GWAIT_MODE=$mode" @rtl
    if ($LASTEXITCODE -ne 0) { throw "Verilator elaboration failed for wait mode $mode ($LASTEXITCODE)" }

    $timeShim = Join-Path $buildDir 'sc_time_stamp.cpp'
    Set-Content -LiteralPath $timeShim -Value 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
    $exe = Join-Path $buildDir 'sprite_overflow_prg_ab_tb.exe'
    $cppFiles = @(Get-ChildItem -LiteralPath $buildDir -Filter '*.cpp' | ForEach-Object { '"' + $_.FullName + '"' })
    $runtime = Join-Path $verilatorRoot 'include'
    $compile = 'call "' + $vsDevCmd + '" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"' + $buildDir + '" /I"' + $runtime + '" /I"' + (Join-Path $runtime 'vltstd') + '" ' + ($cppFiles -join ' ') + ' "' + (Join-Path $runtime 'verilated.cpp') + '" "' + (Join-Path $runtime 'verilated_timing.cpp') + '" "' + (Join-Path $runtime 'verilated_threads.cpp') + '" /Fe:"' + $exe + '" /link /SUBSYSTEM:CONSOLE'
    Push-Location $buildRoot
    try { & $env:ComSpec /d /c $compile } finally { Pop-Location }
    if ($LASTEXITCODE -ne 0) { throw "Sprite overflow PRG A/B compile failed for wait mode $mode ($LASTEXITCODE)" }
    $log = Join-Path $distDir "sprite_overflow_prg_ab_mode_$mode.log"
    Push-Location $buildRoot
    try { & $exe 2>&1 | Tee-Object -FilePath $log } finally { Pop-Location }
    if ($LASTEXITCODE -ne 0) { throw "Sprite overflow PRG A/B simulation failed for wait mode $mode ($LASTEXITCODE)" }
}
