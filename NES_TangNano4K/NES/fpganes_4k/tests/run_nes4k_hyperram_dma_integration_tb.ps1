param(
    [switch]$BoardCpuDmaRom,
    [switch]$V1095RequestTiming,
    [switch]$EnableDiagnostics,
    [switch]$NoDmc,
    [switch]$NoApu
)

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

$buildName = if ($EnableDiagnostics) { 'nes4k_hyperram_dma_integration_debug' } else { 'nes4k_hyperram_dma_integration' }
$buildDir = Join-Path (& "$repoRoot/tools/Get-NesBuildDirectory.ps1") ("sim/" + $buildName + "_" + (Get-Date -Format yyyyMMdd_HHmmss_fff))
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$verilatorOptions = @()
if ($NoDmc) { $verilatorOptions += "-GENABLE_DMC=0" }
if ($NoApu) { $verilatorOptions += "-GENABLE_APU=0" }
if ($EnableDiagnostics) { $verilatorOptions += '-DNES_4K_ENABLE_DIAGNOSTICS' }
$nesSource = Join-Path $repoRoot 'NES\fpganes\src\nes.v'
if ($V1095RequestTiming) {
    if (-not $BoardCpuDmaRom) { throw '-V1095RequestTiming requires -BoardCpuDmaRom for a controlled A/B.' }
    $sourceText = [System.IO.File]::ReadAllText($nesSource)
    $targetLine = 'hyperram_req<=!hyperram_ack;'
    if (($sourceText.Split($targetLine).Length - 1) -ne 1) {
        throw 'Could not isolate the V1.0.96 same-edge REQ assignment for the V1.0.95 A/B.'
    }
    $nesSource = Join-Path $buildDir 'nes_v1095_delayed_req.v'
    [System.IO.File]::WriteAllText($nesSource,$sourceText.Replace($targetLine,'hyperram_req<=0;'),[System.Text.Encoding]::ASCII)
    $verilatorOptions += '-GEXPECT_EARLY_REQ=0'
}
if ($BoardCpuDmaRom) {
    $payloadPath = Join-Path $repoRoot 'dist\V1.0.96\cpu_dma_board_test.payload.bin'
    if (-not (Test-Path -LiteralPath $payloadPath)) { throw "Focused board CPU/DMA payload not found: $payloadPath" }
    $payload = [System.IO.File]::ReadAllBytes($payloadPath)
    if ($payload.Length -ne 73736) { throw "Unexpected focused payload size: $($payload.Length)" }
    $prgHex = Join-Path $buildDir 'board_cpu_dma_prg.hex'
    $prgLines = [string[]]::new(16384)
    for ($i = 0; $i -lt $prgLines.Length; $i++) { $prgLines[$i] = $payload[$i].ToString('X2') }
    Set-Content -LiteralPath $prgHex -Value $prgLines -Encoding ascii
    $verilatorOptions += '-GUSE_BOARD_CPU_DMA_ROM=1'
}
$env:VERILATOR_ROOT = $verilatorRoot
$rtl = @(
    (Join-Path $PSScriptRoot 'hyperram_burst16_user_model.v'),
    (Join-Path $PSScriptRoot 'nes4k_hyperram_dma_integration_tb.sv'),
    (Join-Path $repoRoot 'NES\fpganes\src\NES4KMemoryController.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\NES4KGowinHyperRAM.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\NESClockGen.v'),
    $nesSource,
    (Join-Path $repoRoot 'NES\fpganes\src\compat.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\cpu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\ppu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\apu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\mmu.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\MicroCode.v'),
    (Join-Path $repoRoot 'NES\fpganes\src\rs232c_tx_rx.v')
)
& $verilator --cc --exe --main --timing -Wno-fatal -Wno-WIDTHEXPAND -Wno-PINMISSING --top-module nes4k_hyperram_dma_integration_tb --Mdir $buildDir @verilatorOptions @rtl
if ($LASTEXITCODE -ne 0) { throw "Verilator elaboration failed ($LASTEXITCODE)" }

$timeShim = Join-Path $buildDir 'sc_time_stamp.cpp'
Set-Content -LiteralPath $timeShim -Value 'double sc_time_stamp() { return 0.0; }' -Encoding ascii
$exe = Join-Path $buildDir 'nes4k_hyperram_dma_integration_tb.exe'
$cppFiles = @(Get-ChildItem -LiteralPath $buildDir -Filter '*.cpp' | ForEach-Object { '"' + $_.FullName + '"' })
$runtime = Join-Path $verilatorRoot 'include'
$compile = 'call "' + $vsDevCmd + '" -arch=amd64 && cl /nologo /std:c++20 /EHsc /I"' + $buildDir + '" /I"' + $runtime + '" /I"' + (Join-Path $runtime 'vltstd') + '" ' + ($cppFiles -join ' ') + ' "' + (Join-Path $runtime 'verilated.cpp') + '" "' + (Join-Path $runtime 'verilated_timing.cpp') + '" "' + (Join-Path $runtime 'verilated_threads.cpp') + '" /Fe:"' + $exe + '" /link /SUBSYSTEM:CONSOLE && "' + $exe + '"'
Push-Location $buildDir
try { & $env:ComSpec /d /c $compile } finally { Pop-Location }
$simulationExitCode = $LASTEXITCODE
$traceName = if ($V1095RequestTiming) { 'board_cpu_dma_v1095_trace.csv' } elseif ($BoardCpuDmaRom) { 'board_cpu_dma_trace.csv' } elseif ($EnableDiagnostics) { 'integration_synthetic_debug_trace.csv' } else { 'integration_synthetic_trace.csv' }
$tracePath = Join-Path $buildDir 'hyperram_request_trace.csv'
$evidenceDir = Join-Path $buildDir 'evidence'
New-Item -ItemType Directory -Force -Path $evidenceDir | Out-Null
if (Test-Path -LiteralPath $tracePath) {
    Copy-Item -LiteralPath $tracePath -Destination (Join-Path $evidenceDir $traceName) -Force
    Write-Host "Request trace saved: $(Join-Path $evidenceDir $traceName)"
} elseif ($simulationExitCode -eq 0) {
    throw "Simulation did not produce request trace: $tracePath"
}
if ($simulationExitCode -ne 0) { throw "NES/HyperRAM integration testbench failed ($simulationExitCode)" }
