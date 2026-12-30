param([switch]$CompareBaseline)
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

$buildDir = Join-Path (& "$repoRoot/tools/Get-NesBuildDirectory.ps1") 'sim/apu_timer_regression'
$top = 'apu_timer_regression_tb'
if ($CompareBaseline) {
    $buildDir += '_compare'
    $top = 'apu_equivalence_tb'
}
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$env:VERILATOR_ROOT = $verilatorRoot
$rtl = @(
    (Join-Path $PSScriptRoot "$top.sv"),
    (Join-Path $repoRoot 'NES\fpganes\src\apu.v')
)
if ($CompareBaseline) {
    $base = '722e1be308f222449e5663781ab0692bb18514eb'
    $original = git -C $repoRoot show "$($base):NES_TangNano4K/NES/fpganes/src/apu.v"
    if ($LASTEXITCODE) { throw "Cannot read reference APU at $base" }
    $reference = Join-Path $buildDir 'reference_apu.v'
    $original -replace '\b(APU|LenCtr_Lookup|SquareChan|TriangleChan|NoiseChan|DmcChan|ApuLookupTable|ApuLookupTableReference)\b','reference_$1' |
        Set-Content -LiteralPath $reference -Encoding ascii
    $rtl += $reference
}
& $verilator --cc --exe --main --timing -Wno-WIDTHEXPAND -Wno-ASCRANGE -Wno-PINMISSING --top-module $top --Mdir $buildDir @rtl
if ($LASTEXITCODE -ne 0) { throw "Verilator elaboration failed ($LASTEXITCODE)" }

$timeShim = Join-Path $buildDir 'sc_time_stamp.cpp'
Set-Content -LiteralPath $timeShim -Value 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
$exe = Join-Path $buildDir "$top.exe"
$cppFiles = @(Get-ChildItem -LiteralPath $buildDir -Filter '*.cpp' | ForEach-Object { '"' + $_.FullName + '"' })
$runtime = Join-Path $verilatorRoot 'include'
$compile = 'call "' + $vsDevCmd + '" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"' + $buildDir + '" /I"' + $runtime + '" /I"' + (Join-Path $runtime 'vltstd') + '" ' + ($cppFiles -join ' ') + ' "' + (Join-Path $runtime 'verilated.cpp') + '" "' + (Join-Path $runtime 'verilated_timing.cpp') + '" "' + (Join-Path $runtime 'verilated_threads.cpp') + '" /Fe:"' + $exe + '" /link /SUBSYSTEM:CONSOLE && "' + $exe + '"'
Push-Location $buildDir
try {
    & $env:ComSpec /d /c $compile
} finally {
    Pop-Location
}
if ($LASTEXITCODE -ne 0) { throw "APU timer regression testbench failed ($LASTEXITCODE)" }
