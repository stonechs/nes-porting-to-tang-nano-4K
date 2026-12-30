param(
  [string]$Verilator = "$env:LOCALAPPDATA/oss-cad-suite/bin/verilator_bin.exe",
  [string]$GitBash = "C:/Program Files/Git/bin/bash.exe",
  [string]$VerilatorRoot = "$env:LOCALAPPDATA/oss-cad-suite/share/verilator"
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$src = Join-Path $root 'NES/fpganes/src'
$out = Join-Path (& "$root/tools/Get-NesBuildDirectory.ps1") ("sim/verilator_nrom_loader_word_" + (Get-Date -Format yyyyMMdd_HHmmss_fff))
New-Item -ItemType Directory -Force $out | Out-Null
$env:VERILATOR_ROOT = $VerilatorRoot.Replace('\', '/')
& $Verilator --cc --exe --main --timing -Wno-fatal -Wno-PINMISSING -Wno-COMBDLY -Wno-TIMESCALEMOD -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-CASEINCOMPLETE -CFLAGS '-D_GLIBCXX_USE_CXX11_ABI=0' --top-module nrom_loader_word_tb --Mdir $out (Join-Path $PSScriptRoot 'hyperram_burst16_user_model.v') (Join-Path $src 'NES4KGowinHyperRAM.v') (Join-Path $src 'NES4KMemoryController.v') (Join-Path $PSScriptRoot 'nrom_loader_word_tb.sv')
if ($LASTEXITCODE -ne 0) { throw 'Verilator compilation failed' }
# Git Bash provides make and the Unix shell expected by the generated makefile.
# ABI=0 matches the installed Windows OSS CAD Suite C++ runtime on this host.
Push-Location $out
try { & $GitBash -c 'make -f Vnrom_loader_word_tb.mk SHELL=/usr/bin/bash VERILATOR_ROOT=$VERILATOR_ROOT' } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw 'Simulation build failed' }
& (Join-Path $out 'Vnrom_loader_word_tb.exe')
if ($LASTEXITCODE -ne 0) { throw 'Simulation failed' }
