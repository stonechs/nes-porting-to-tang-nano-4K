param([string]$Verilator="$env:LOCALAPPDATA/oss-cad-suite/bin/verilator_bin.exe",
 [string]$GitBash="C:/Program Files/Git/bin/bash.exe",
 [string]$VerilatorRoot="$env:LOCALAPPDATA/oss-cad-suite/share/verilator")
$ErrorActionPreference='Stop'
$src=Join-Path $PSScriptRoot '../../NES/fpganes/src'
$out=Join-Path $PSScriptRoot 'sim_build'
New-Item -ItemType Directory -Force $out | Out-Null
$env:VERILATOR_ROOT=$VerilatorRoot.Replace('\','/')
& $Verilator --cc --exe --main --timing -Wno-fatal -CFLAGS '-D_GLIBCXX_USE_CXX11_ABI=0' --top-module hyperram_bist_tb --Mdir $out "$PSScriptRoot/litex_hyperram_safe_core.v" "$PSScriptRoot/hyperram_safe_bridge.v" "$PSScriptRoot/hyperram_bist_engine.v" "$PSScriptRoot/hyperram_bist_tb.sv"
if ($LASTEXITCODE) {throw 'Verilator failed'}
Push-Location $out
try { & $GitBash -c 'make -f Vhyperram_bist_tb.mk SHELL=/usr/bin/bash VERILATOR_ROOT=$VERILATOR_ROOT' } finally {Pop-Location}
if ($LASTEXITCODE) {throw 'Build failed'}
& "$out/Vhyperram_bist_tb.exe"
if ($LASTEXITCODE) {throw 'Simulation failed'}
