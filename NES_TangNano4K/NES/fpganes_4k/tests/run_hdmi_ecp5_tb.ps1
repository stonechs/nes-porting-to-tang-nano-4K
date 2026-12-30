param([switch]$CompareBaseline, [switch]$Generic)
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

$buildDir = Join-Path (& "$repoRoot/tools/Get-NesBuildDirectory.ps1") 'sim/hdmi_ecp5'
if ($CompareBaseline) { $buildDir += '_compare' }
if ($Generic) { $buildDir += '_generic' }
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$env:VERILATOR_ROOT = $verilatorRoot
$src = Join-Path $repoRoot 'NES\fpganes\src'
$rtl = @((Join-Path $PSScriptRoot 'hdmi_ecp5_tb.sv'), (Join-Path $src 'NES4KHdmiAudio.v'),
         (Join-Path $src 'NES_TN4K.v'))
$rtl += @(Get-ChildItem (Join-Path $src 'hdmi_ecp5') -Filter '*.v' | ForEach-Object { $_.FullName })

if ($Generic) { $rtl += '-DHDMI_GENERIC' }
if ($CompareBaseline) {
    # Use the immutable V3.1.20 source, even after the experiment is committed.
    $base = '3fb858c9e5c446d28f76a8e390682313b8816513'
    $dir = 'NES_TangNano4K/NES/fpganes/src/hdmi_ecp5'
    foreach ($name in 'ecp5_hdmi_fixed.v','ecp5_picker_fixed.v','hdmi_packet_assembler.v',
                      'hdmi_tmds_channel.v','hdmi_audio_sample_packet.v') {
        $original = git -C $repoRoot show "$($base):$dir/$name"
        if ($LASTEXITCODE) { throw "Cannot read $name at $base" }
        $reference = Join-Path $buildDir "reference_$name"
        $original -replace '\b(hdmi|hdmi_packet_picker|hdmi_packet_assembler|hdmi_tmds_channel|hdmi_audio_sample_packet)\b', 'reference_$1' |
            Set-Content -LiteralPath $reference -Encoding ascii
        $rtl += $reference
    }
    $rtl += '-DHDMI_COMPARE_BASELINE'
}

& $verilator --cc --exe --main --timing -Wno-fatal -Wno-WIDTHEXPAND --top-module hdmi_ecp5_tb --Mdir $buildDir @rtl
if ($LASTEXITCODE -ne 0) { throw "Verilator elaboration failed ($LASTEXITCODE)" }

$timeShim = Join-Path $buildDir 'sc_time_stamp.cpp'
Set-Content -LiteralPath $timeShim -Value 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
$exe = Join-Path $buildDir 'hdmi_ecp5_tb.exe'
$cppFiles = @(Get-ChildItem -LiteralPath $buildDir -Filter '*.cpp' | ForEach-Object { '"' + $_.FullName + '"' })
$runtime = Join-Path $verilatorRoot 'include'
$compile = 'call "' + $vsDevCmd + '" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"' + $buildDir + '" /I"' + $runtime + '" /I"' + (Join-Path $runtime 'vltstd') + '" ' + ($cppFiles -join ' ') + ' "' + (Join-Path $runtime 'verilated.cpp') + '" "' + (Join-Path $runtime 'verilated_timing.cpp') + '" "' + (Join-Path $runtime 'verilated_threads.cpp') + '" /Fe:"' + $exe + '" /link /SUBSYSTEM:CONSOLE && "' + $exe + '"'
Push-Location $buildDir
try {
    & $env:ComSpec /d /c $compile
} finally {
    Pop-Location
}
if ($LASTEXITCODE -ne 0) { throw "HDMI ECP5 testbench failed ($LASTEXITCODE)" }
