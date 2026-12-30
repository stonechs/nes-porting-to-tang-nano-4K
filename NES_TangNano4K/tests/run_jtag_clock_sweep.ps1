param(
    [double[]]$Frequencies = (2..20),
    [int]$Phases = 8,
    [double]$TckMHz = 1,
    [int]$CapDelayNs = 0,
    [int]$LatchMode = 0,
    [switch]$BuildOnly,
    [switch]$SkipBuild
)
$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'NES/fpganes_4k'
$nesRoot = Split-Path -Parent $projectRoot
$src = Join-Path $nesRoot 'fpganes\src\jtag_loader'
$build = Join-Path (& "$projectRoot/../../tools/Get-NesBuildDirectory.ps1") 'sim/jtag_clock_sweep'
New-Item -ItemType Directory -Force -Path $build | Out-Null
if (-not $SkipBuild) {
$toolRoot = Join-Path $env:LOCALAPPDATA 'oss-cad-suite'
$env:VERILATOR_ROOT = Join-Path $toolRoot 'share\verilator'
$verilator = Join-Path $toolRoot 'bin\verilator_bin.exe'
$vswhere = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = (& $vswhere -latest -products '*' -property installationPath | Select-Object -First 1)
$dev = Join-Path $vs 'Common7\Tools\VsDevCmd.bat'
& $verilator --cc --exe --main --timing -Wno-fatal -Wno-ZERODLY --top-module jtag_clock_sweep_tb --Mdir $build (Join-Path $PSScriptRoot 'jtag_clock_sweep_tb.sv') (Join-Path $src 'jtag_user1_word_loader_sync_ip.v') (Join-Path $src 'jtag_user1_word_loader_ram.v')
if ($LASTEXITCODE -ne 0) { throw 'Verilator elaboration failed' }
Set-Content -LiteralPath (Join-Path $build 'sc_time_stamp.cpp') -Value 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
$cpp = @(Get-ChildItem -LiteralPath $build -Filter '*.cpp' | ForEach-Object { '"' + $_.FullName + '"' })
$inc = Join-Path $env:VERILATOR_ROOT 'include'
$exe = Join-Path $build 'jtag_clock_sweep_tb.exe'
$compile = 'call "' + $dev + '" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"' + $build + '" /I"' + $inc + '" /I"' + $inc + '\vltstd" ' + ($cpp -join ' ') + ' "' + $inc + '\verilated.cpp" "' + $inc + '\verilated_timing.cpp" "' + $inc + '\verilated_threads.cpp" /Fe:"' + $exe + '" /link /SUBSYSTEM:CONSOLE'
Push-Location $build
try {
    & $env:ComSpec /d /c $compile
    if ($LASTEXITCODE -ne 0) { throw 'C++ compilation failed' }
} finally { Pop-Location }
}
$exe = Join-Path $build 'jtag_clock_sweep_tb.exe'
if ($BuildOnly) { return }
if ($Phases -lt 1 -or $Phases -gt 8 -or $TckMHz -le 0 -or $CapDelayNs -lt 0 -or $CapDelayNs -ge (250 / $TckMHz) -or $LatchMode -notin @(0,1)) { throw 'Invalid sweep settings' }
$rows = foreach ($freq in $Frequencies) {
    for ($phase=0; $phase -lt $Phases; $phase++) {
        $lines = & $exe "+SYS_MHZ=$freq" "+TCK_MHZ=$TckMHz" "+PHASE=$phase" "+CAP_DELAY=$CapDelayNs" "+LATCH=$LatchMode"
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed at $freq MHz phase $phase" }
        $line = $lines | Where-Object { $_ -match '^RESULT ' } | Select-Object -First 1
        if ($line -notmatch 'write=(\d+) raw=(\d+) corrected=(\d+) left=(\d+) right=(\d+) capdelay=(\d+) latch=(\d+) status=([0-9a-fA-F]+)') { throw "Missing result: $line" }
        [pscustomobject]@{ SysMHz=$freq; TckMHz=$TckMHz; Phase=$phase; WriteErrors=[int]$Matches[1]; RawErrors=[int]$Matches[2]; CorrectedErrors=[int]$Matches[3]; LeftMatches=[int]$Matches[4]; RightMatches=[int]$Matches[5]; CapDelayNs=$CapDelayNs; LatchMode=$LatchMode; Status=$Matches[8] }
    }
}
$csv = Join-Path $build ("results_tck{0}_cap{1}_latch{2}.csv" -f $TckMHz,$CapDelayNs,$LatchMode)
$rows | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding utf8
$rows | Group-Object SysMHz | ForEach-Object {
    $g=$_.Group
    [pscustomobject]@{ SysMHz=$_.Name; Phases=$g.Count; WriteFail=@($g | Where-Object WriteErrors -gt 0).Count; RawFail=@($g | Where-Object RawErrors -gt 0).Count; CorrectedFail=@($g | Where-Object CorrectedErrors -gt 0).Count }
} | Format-Table -AutoSize
Write-Host "CSV: $csv"

